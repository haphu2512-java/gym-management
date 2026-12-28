// Modal thêm/sửa sản phẩm, nhập hàng, ảnh
export default function ProductFormModal({
  editingProduct,
  form,
  setForm,
  imageFile,
  setImageFile,
  uploadingImage,
  handleAddOrUpdate,
  setShowModal,
}) {
  return (
    <div className="modal-backdrop" onClick={() => setShowModal(false)}>
      <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
        <h3>{editingProduct ? 'Cập nhật / Nhập hàng' : 'Thêm sản phẩm nước'}</h3>
        <form className="modern-form" onSubmit={handleAddOrUpdate}>
          <div style={{ marginBottom: '12px' }}>
            <label className="cell-sub" style={{ display: 'block', marginBottom: '4px' }}>Tên sản phẩm</label>
            <input
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              placeholder="Tên sản phẩm (ví dụ: Nước suối)"
              required
            />
          </div>

          <div className="form-grid-2">
            <div>
              <label className="cell-sub" style={{ display: 'block', marginBottom: '4px' }}>Giá bán (VNĐ)</label>
              <input
                type="number"
                value={form.price}
                onChange={(e) => setForm({ ...form, price: e.target.value })}
                placeholder="Giá bán"
                required
              />
            </div>
            <div>
              <label className="cell-sub" style={{ display: 'block', marginBottom: '4px' }}>Tồn kho hiện tại</label>
              <input
                type="number"
                value={form.stock_quantity}
                onChange={(e) => setForm({ ...form, stock_quantity: e.target.value })}
                placeholder="Số lượng"
                required
                disabled={editingProduct !== null}
              />
            </div>
          </div>

          {editingProduct && (
            <div style={{ marginTop: '12px', padding: '12px', background: 'var(--ok-soft)', borderRadius: 'var(--radius)', border: '1px solid var(--ok-line)' }}>
              <label className="cell-sub" style={{ display: 'block', marginBottom: '4px', color: 'var(--ok)', fontWeight: 'bold' }}>Nhập thêm hàng (+)</label>
              <input
                type="number"
                value={form.restock_quantity}
                onChange={(e) => setForm({ ...form, restock_quantity: e.target.value })}
                placeholder="Số lượng nhập thêm"
                style={{ borderColor: 'var(--ok)' }}
              />
              <p style={{ margin: '4px 0 0 0', fontSize: '11px', color: 'var(--ok)' }}>
                Hệ thống sẽ cộng thêm số này vào tồn kho mới nhất trên server (không bị ghi đè nếu máy khác vừa bán).
              </p>
            </div>
          )}

          {editingProduct && (
            <div style={{ marginTop: '12px', padding: '12px', background: 'var(--warn-soft)', borderRadius: 'var(--radius)', border: '1px solid var(--warn-soft)' }}>
              <label className="cell-sub" style={{ display: 'block', marginBottom: '4px', color: 'var(--warn-ink)', fontWeight: 'bold' }}>Kiểm kê: số đếm thực tế (tùy chọn)</label>
              <input
                type="number"
                min="0"
                value={form.count_quantity ?? ''}
                onChange={(e) => setForm({ ...form, count_quantity: e.target.value })}
                placeholder="Để trống nếu không kiểm kê"
              />
              <p style={{ margin: '4px 0 0 0', fontSize: '11px', color: 'var(--warn-ink)' }}>
                Đặt tồn kho bằng đúng số đếm được và ghi nhật ký "Kiểm kê kho" (lưu số trước/sau để đối chiếu lệch).
              </p>
            </div>
          )}

          <div style={{ marginTop: '12px' }}>
            <label className="cell-sub" style={{ display: 'block', marginBottom: '4px', fontWeight: 'bold' }}>Hình ảnh sản phẩm</label>
            <input
              type="file"
              accept="image/*"
              onChange={(e) => {
                if (e.target.files && e.target.files[0]) {
                  setImageFile(e.target.files[0]);
                }
              }}
              style={{ width: '100%', padding: '6px', border: '1px solid var(--line-strong)', borderRadius: 'var(--radius)' }}
            />

            {/* Preview Image */}
            {(imageFile || form.image_url) && (
              <div style={{ marginTop: '10px', display: 'flex', alignItems: 'center', gap: '10px' }}>
                <img
                  src={imageFile ? URL.createObjectURL(imageFile) : form.image_url}
                  alt="Xem trước hình ảnh"
                  style={{ width: '64px', height: '64px', objectFit: 'cover', borderRadius: 'var(--radius)', border: '1px solid var(--line)' }}
                />
                <div style={{ fontSize: '12px', color: 'var(--muted)' }}>
                  {imageFile ? (
                    <span style={{ color: 'var(--brand-ink)', fontWeight: 'bold' }}>Ảnh mới đã chọn (Sẽ tải lên khi nhấn lưu)</span>
                  ) : (
                    <span>Ảnh hiện tại trên Cloudinary</span>
                  )}
                </div>
              </div>
            )}
          </div>

          <div style={{ marginTop: '12px' }}>
            <label className="cell-sub" style={{ display: 'block', marginBottom: '4px' }}>Ghi chú</label>
            <textarea
              rows={3}
              value={form.note}
              onChange={(e) => setForm({ ...form, note: e.target.value })}
              placeholder="Mô tả sản phẩm hoặc ghi chú nhập hàng..."
            />
          </div>

          <div className="modal-actions" style={{ marginTop: '20px' }}>
            <button type="button" className="ghost-btn" onClick={() => setShowModal(false)} disabled={uploadingImage}>Hủy</button>
            <button type="submit" className="primary-btn" disabled={uploadingImage}>
              {uploadingImage ? 'Đang tải ảnh...' : 'Lưu thay đổi'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
