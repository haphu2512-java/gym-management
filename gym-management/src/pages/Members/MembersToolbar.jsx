import { Plus, Search, FileSpreadsheet } from 'lucide-react';

export default function MembersToolbar({
  activeTab,
  setActiveTab,
  searchTerm,
  setSearchTerm,
  filterStatus,
  setFilterStatus,
  filterDate,
  setFilterDate,
  onAddMember,
  onExportExcel,
  profile
}) {
  return (
    <>
      <div className="tab-bar">
        <button
          className={`tab-btn ${activeTab === 'active' ? 'active' : ''}`}
          onClick={() => setActiveTab('active')}
        >
          Hội viên đang tập
        </button>
        <button
          className={`tab-btn ${activeTab === 'suspended' ? 'active' : ''}`}
          onClick={() => setActiveTab('suspended')}
        >
          Danh sách bảo lưu
        </button>
        <button
          className={`tab-btn ${activeTab === 'services' ? 'active' : ''}`}
          onClick={() => setActiveTab('services')}
        >
          Dịch vụ (Tập ngày, PT...)
        </button>
      </div>

      {activeTab !== 'services' && (
        <div className="modern-toolbar toolbar-grid-mobile">
          <div className="search-box">
            <Search size={16} />
            <input
              type="text"
              value={searchTerm}
              placeholder="Tìm theo tên, Mã HV hoặc ghi chú..."
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>

          <input
            type="date"
            value={filterDate}
            onChange={(e) => setFilterDate(e.target.value)}
            style={{ padding: '8px', borderRadius: 'var(--radius)', border: '1px solid var(--line)', minWidth: '130px' }}
            title="Lọc theo ngày đăng ký hoặc hết hạn"
          />

          <select
            value={filterStatus}
            onChange={(e) => setFilterStatus(e.target.value)}
            style={{ padding: '8px', borderRadius: 'var(--radius)', border: '1px solid var(--line)' }}
          >
            <option value="all">Tất cả</option>
            <option value="missing_code">Chưa gắn Mã HV</option>
            <option value="expired">Hết hạn</option>
          </select>
          {profile?.role === 'admin' && (
            <button
              type="button"
              className="ghost-btn"
              onClick={onExportExcel}
              title="Xuất danh sách hội viên ra Excel"
              style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--ok)', border: '1px solid var(--ok)' }}
            >
              <FileSpreadsheet size={16} /> Xuất Excel
            </button>
          )}
          <button type="button" className="primary-btn toolbar-main-action" onClick={onAddMember} style={{ marginLeft: 'auto' }}>
            <Plus size={16} /> Thêm hội viên
          </button>
        </div>
      )}
    </>
  );
}
