import supabase from '../config/supabase';

const PRODUCT_TABLE = 'products';

export const productService = {
  async getAllProducts() {
    const { data, error } = await supabase
      .from(PRODUCT_TABLE)
      .select('*')
      .is('deleted_at', null)
      .order('name');
    if (error) throw new Error(error.message);
    return data || [];
  },

  async addProduct(payload) {
    const { data, error } = await supabase.from(PRODUCT_TABLE).insert([payload]).select().single();
    if (error) throw new Error(error.message);
    return data;
  },

  async updateProduct(id, payload) {
    const { data, error } = await supabase
      .from(PRODUCT_TABLE)
      .update(payload)
      .eq('id', id)
      .select()
      .single();
    if (error) throw new Error(error.message);
    return data;
  },

  // Nhập thêm hàng (mode 'restock') hoặc kiểm kê đặt tồn thực tế (mode 'set').
  // Server tự cộng trên số tồn mới nhất và ghi nhật ký trong cùng transaction.
  async adjustStock(productId, mode, quantity, staffMemberId = null, note = '') {
    const { data, error } = await supabase.rpc('adjust_product_stock', {
      p_product_id: productId,
      p_mode: mode,
      p_quantity: Number(quantity),
      p_staff_id: staffMemberId ?? null,
      p_note: note || null,
    });
    if (error) throw new Error(error.message);
    return data;
  },

  async sellProduct(product, quantity, shiftId, authId, staffId, paymentMethod = 'TM') {
    const qty = Number(quantity || 1);
    // Use atomic transaction function
    const { data, error } = await supabase.rpc('sell_bottle_transaction', {
      p_product_id: product.id,
      p_shift_id: shiftId,
      p_auth_id: authId ?? null,
      p_staff_id: staffId ?? null, // undefined sẽ bị bỏ khỏi body, PostgREST báo không tìm thấy hàm
      p_quantity: qty,
      p_total_price: null, // server tự tính từ giá sản phẩm
      p_payment_method: paymentMethod,
      p_sold_at: null
    });

    if (error) throw new Error('Bán hàng thất bại: ' + error.message);
    if (data?.success === false) throw new Error(data.error || 'Bán hàng thất bại');

    return data;
  },

  async deleteProduct(id) {
    // Use soft delete instead of hard delete
    const { error } = await supabase
      .from(PRODUCT_TABLE)
      .update({ deleted_at: new Date().toISOString() })
      .eq('id', id);
    if (error) throw new Error(error.message);
  },

  async getDrinkRevenueForShift(shiftId, paymentMethod = null) {
    if (!shiftId) return 0;
    let query = supabase
      .from('sales_logs')
      .select('total_price')
      .eq('shift_id', shiftId);
    
    if (paymentMethod) {
      query = query.eq('payment_method', paymentMethod);
    }

    const { data, error } = await query;
    if (error) throw new Error(error.message);
    return data.reduce((sum, item) => sum + Number(item.total_price || 0), 0);
  },

  // Tổng doanh thu nước, tính bằng SQL
  async getTotalDrinkRevenue(filters = {}) {
    const { data, error } = await supabase.rpc('get_revenue_summary', {
      p_start: filters.startDate || null,
      p_end: filters.endDate || null,
    });
    if (error) throw new Error(error.message);
    return Number(data?.water || 0);
  },

  async getFilteredSalesLogs(filters = {}) {
    let query = supabase
      .from('sales_logs')
      .select(`
        *,
        products (name),
        profiles:sold_by (full_name),
        staff_members:sold_by_member (full_name),
        shifts!inner (id, shift_name, status)
      `)
      .order('sold_at', { ascending: false });

    if (filters.date) {
      const startOfDay = new Date(filters.date);
      startOfDay.setHours(0, 0, 0, 0);
      const endOfDay = new Date(filters.date);
      endOfDay.setHours(23, 59, 59, 999);
      query = query.gte('sold_at', startOfDay.toISOString())
                   .lte('sold_at', endOfDay.toISOString());
    }

    if (filters.shiftName) {
      query = query.eq('shifts.shift_name', filters.shiftName);
    }

    if (filters.paymentMethod) {
      query = query.eq('payment_method', filters.paymentMethod);
    }
    
    query = query.limit(200);

    const { data, error } = await query;
    if (error) throw new Error(error.message);
    return data || [];
  },

  // Hoàn tác bán nước: xóa giao dịch và cộng lại kho trong một transaction ở server.
  // Server kiểm tra quyền: admin, hoặc người bán trong ca còn mở.
  async rollbackSale(saleId, staffId) {
    const { error } = await supabase.rpc('rollback_sale', {
      p_sale_id: saleId,
      p_staff_id: staffId || null,
    });
    if (error) throw new Error(error.message);
    return { success: true };
  },
};

