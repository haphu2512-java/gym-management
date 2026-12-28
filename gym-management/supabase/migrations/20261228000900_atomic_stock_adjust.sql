-- ============================================================
-- Nhập kho / kiểm kê nguyên tử (28/12/2026)
-- Lỗi cũ: form Sửa sản phẩm ghi đè stock_quantity = (số tồn lúc mở trang) + nhập thêm.
-- Nếu giữa lúc mở trang và lúc bấm Lưu có nhân viên bán nước ở máy khác,
-- các chai đã bán bị "cộng trả" lại -> tồn trên máy cao hơn thực tế.
-- Hàm mới cộng/đặt tồn ngay trên server (khóa dòng) và ghi nhật ký trong cùng transaction.
-- ============================================================

BEGIN;

-- p_mode = 'restock': cộng thêm p_quantity (nhập hàng, p_quantity > 0)
-- p_mode = 'set'    : đặt tồn = p_quantity (kiểm kê thực tế, p_quantity >= 0)
CREATE OR REPLACE FUNCTION adjust_product_stock(
  p_product_id UUID,
  p_mode TEXT,
  p_quantity INT,
  p_staff_id UUID DEFAULT NULL,
  p_note TEXT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user UUID := require_login();
  v_before INT;
  v_after INT;
  v_name TEXT;
  v_action TEXT;
BEGIN
  IF NOT is_admin() THEN RAISE EXCEPTION 'Chỉ Admin mới được nhập/kiểm kê kho.'; END IF;
  IF p_mode NOT IN ('restock', 'set') THEN RAISE EXCEPTION 'Chế độ không hợp lệ'; END IF;
  IF p_quantity IS NULL OR p_quantity < 0 OR (p_mode = 'restock' AND p_quantity = 0) THEN
    RAISE EXCEPTION 'Số lượng không hợp lệ';
  END IF;

  SELECT stock_quantity, name INTO v_before, v_name
  FROM products
  WHERE id = p_product_id AND deleted_at IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Không tìm thấy sản phẩm'; END IF;

  v_before := COALESCE(v_before, 0);
  v_after := CASE p_mode WHEN 'restock' THEN v_before + p_quantity ELSE p_quantity END;
  v_action := CASE p_mode WHEN 'restock' THEN 'Nhập/Sửa kho' ELSE 'Kiểm kê kho' END;

  UPDATE products SET stock_quantity = v_after WHERE id = p_product_id;

  INSERT INTO staff_logs (staff_id, staff_member_id, action, target_item, details, note, created_at)
  VALUES (
    v_user, p_staff_id, v_action, v_name,
    json_build_object('before', v_before, 'after', v_after, 'mode', p_mode, 'quantity', p_quantity),
    COALESCE(NULLIF(p_note, ''), CASE p_mode WHEN 'restock' THEN 'Nhập thêm hàng' ELSE 'Kiểm kê thực tế' END),
    NOW()
  );

  RETURN json_build_object('success', true, 'before', v_before, 'after', v_after);
END;
$$;

REVOKE EXECUTE ON FUNCTION adjust_product_stock(UUID, TEXT, INT, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION adjust_product_stock(UUID, TEXT, INT, UUID, TEXT) TO authenticated, service_role;

COMMIT;
