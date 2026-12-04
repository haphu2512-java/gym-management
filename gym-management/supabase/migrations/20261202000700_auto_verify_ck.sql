-- ============================================================
-- Chuyển khoản (CK) hội viên mặc định đã duyệt (is_verified = true)
-- Để doanh thu CK luôn được tính ngay vào doanh thu mà không cần Admin duyệt tay.
-- ============================================================

BEGIN;

-- 1. Duyệt toàn bộ giao dịch CK đang chờ trước đây
UPDATE payment_logs
SET is_verified = true
WHERE is_verified IS DISTINCT FROM true;

UPDATE member_logs
SET is_payment_verified = true
WHERE payment_method IN ('TM', 'CK')
  AND is_payment_verified IS DISTINCT FROM true;

ALTER TABLE member_logs
  ALTER COLUMN is_payment_verified SET DEFAULT TRUE;

-- 2. Tạo hội viên: is_verified & is_payment_verified luôn = true
CREATE OR REPLACE FUNCTION create_member_transaction(
  p_code TEXT, p_name TEXT, p_package_type INT, p_membership_category TEXT,
  p_fee NUMERIC, p_payment_method TEXT, p_shift_id UUID, p_staff_id UUID,
  p_fingerprint_status BOOLEAN, p_note TEXT, p_start_date DATE,
  p_created_at TIMESTAMP WITH TIME ZONE, -- không dùng: thời điểm lấy từ NOW()
  p_idempotency_key TEXT DEFAULT NULL
) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user UUID := require_login();
  v_now TIMESTAMP WITH TIME ZONE := NOW();
  v_member_id UUID; v_payment_id UUID; v_end_date DATE; v_log_id UUID;
BEGIN
  IF p_package_type IS NULL OR p_package_type < 1 OR p_package_type > 36 THEN RAISE EXCEPTION 'Gói tập phải từ 1 đến 36 tháng'; END IF;
  IF COALESCE(p_fee, 0) < 0 THEN RAISE EXCEPTION 'Học phí không hợp lệ'; END IF;
  IF p_payment_method NOT IN ('TM', 'CK') THEN RAISE EXCEPTION 'Hình thức thanh toán không hợp lệ'; END IF;
  IF NOT EXISTS (SELECT 1 FROM shifts WHERE id = p_shift_id AND status = 'open') THEN
    RAISE EXCEPTION 'Ca làm việc không tồn tại hoặc đã đóng.';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT member_id INTO v_member_id
    FROM member_logs
    WHERE details->>'idempotency_key' = p_idempotency_key
    LIMIT 1;

    IF v_member_id IS NOT NULL THEN
      RETURN json_build_object('success', true, 'member_id', v_member_id, 'idempotent', true);
    END IF;
  ELSE
    SELECT m.id INTO v_member_id
    FROM members m
    JOIN member_logs ml ON m.id = ml.member_id
    WHERE ml.action = 'CREATE'
      AND ml.staff_member_id = p_staff_id
      AND m.full_name = p_name
      AND (p_code IS NULL OR m.member_code = p_code)
      AND m.created_at >= v_now - INTERVAL '5 seconds'
    ORDER BY m.created_at DESC
    LIMIT 1;

    IF v_member_id IS NOT NULL THEN
      RETURN json_build_object('success', true, 'member_id', v_member_id, 'idempotent', true);
    END IF;
  END IF;

  v_end_date := p_start_date + (p_package_type || ' months')::INTERVAL;
  INSERT INTO members (member_code, full_name, fingerprint_status, note, created_at)
  VALUES (p_code, p_name, p_fingerprint_status, p_note, v_now) RETURNING id INTO v_member_id;

  INSERT INTO payment_logs (member_id, shift_id, staff_id, staff_member_id, amount, payment_method, payment_type, is_verified, note, created_at)
  VALUES (v_member_id, p_shift_id, v_user, p_staff_id, COALESCE(p_fee, 0), p_payment_method, 'new', true, NULLIF(p_note, ''), v_now)
  RETURNING id INTO v_payment_id;

  INSERT INTO member_logs (member_id, staff_id, staff_member_id, action, package_type, membership_category, start_date, end_date, fee, payment_method, is_payment_verified, created_at, details)
  VALUES (v_member_id, v_user, p_staff_id, 'CREATE', p_package_type, p_membership_category, p_start_date, v_end_date, COALESCE(p_fee, 0), p_payment_method, true, v_now,
          jsonb_build_object('idempotency_key', p_idempotency_key, 'payment_id', v_payment_id));

  INSERT INTO staff_logs (staff_id, staff_member_id, action, target_item, details, created_at)
  VALUES (v_user, p_staff_id, 'Tạo hội viên mới', p_name, json_build_object('code', p_code, 'fee', p_fee, 'idempotency_key', p_idempotency_key), v_now);

  RETURN json_build_object('success', true, 'member_id', v_member_id);
END;
$$;

-- 3. Gia hạn hội viên: is_verified & is_payment_verified luôn = true
CREATE OR REPLACE FUNCTION renew_member_transaction(
  p_member_id UUID, p_package_type INT, p_membership_category TEXT,
  p_fee NUMERIC, p_payment_method TEXT, p_shift_id UUID, p_staff_id UUID,
  p_start_date DATE,
  p_created_at TIMESTAMP WITH TIME ZONE DEFAULT NULL, -- không dùng: thời điểm lấy từ NOW()
  p_idempotency_key TEXT DEFAULT NULL,
  p_note TEXT DEFAULT NULL
) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user UUID := require_login();
  v_now TIMESTAMP WITH TIME ZONE := NOW();
  v_payment_id UUID; v_end_date DATE; v_name TEXT;
BEGIN
  IF p_package_type IS NULL OR p_package_type < 1 OR p_package_type > 36 THEN RAISE EXCEPTION 'Gói tập phải từ 1 đến 36 tháng'; END IF;
  IF COALESCE(p_fee, 0) < 0 THEN RAISE EXCEPTION 'Học phí không hợp lệ'; END IF;
  IF p_payment_method NOT IN ('TM', 'CK') THEN RAISE EXCEPTION 'Hình thức thanh toán không hợp lệ'; END IF;
  IF NOT EXISTS (SELECT 1 FROM shifts WHERE id = p_shift_id AND status = 'open') THEN
    RAISE EXCEPTION 'Ca làm việc không tồn tại hoặc đã đóng.';
  END IF;

  SELECT full_name INTO v_name FROM members WHERE id = p_member_id AND deleted_at IS NULL;
  IF v_name IS NULL THEN RAISE EXCEPTION 'Không tìm thấy hội viên'; END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT (details->>'payment_id')::UUID INTO v_payment_id
    FROM member_logs
    WHERE member_id = p_member_id AND details->>'idempotency_key' = p_idempotency_key
    LIMIT 1;

    IF v_payment_id IS NOT NULL THEN
      RETURN json_build_object('success', true, 'payment_id', v_payment_id, 'idempotent', true);
    END IF;
  ELSE
    SELECT (details->>'payment_id')::UUID INTO v_payment_id
    FROM member_logs
    WHERE member_id = p_member_id
      AND action = 'RENEW'
      AND staff_member_id = p_staff_id
      AND created_at >= v_now - INTERVAL '5 seconds'
    ORDER BY created_at DESC
    LIMIT 1;

    IF v_payment_id IS NOT NULL THEN
      RETURN json_build_object('success', true, 'payment_id', v_payment_id, 'idempotent', true);
    END IF;
  END IF;

  v_end_date := p_start_date + (p_package_type || ' months')::INTERVAL;

  INSERT INTO payment_logs (member_id, shift_id, staff_id, staff_member_id, amount, payment_method, payment_type, is_verified, note, created_at)
  VALUES (p_member_id, p_shift_id, v_user, p_staff_id, COALESCE(p_fee, 0), p_payment_method, 'renew', true, NULLIF(p_note, ''), v_now)
  RETURNING id INTO v_payment_id;

  INSERT INTO member_logs (member_id, staff_id, staff_member_id, action, package_type, membership_category, start_date, end_date, fee, payment_method, is_payment_verified, note, created_at, details)
  VALUES (p_member_id, v_user, p_staff_id, 'RENEW', p_package_type, p_membership_category, p_start_date, v_end_date, COALESCE(p_fee, 0), p_payment_method, true, NULLIF(p_note, ''), v_now,
          jsonb_build_object('idempotency_key', p_idempotency_key, 'payment_id', v_payment_id));

  IF NULLIF(p_note, '') IS NOT NULL THEN
    UPDATE members SET note = p_note WHERE id = p_member_id;
  END IF;

  INSERT INTO staff_logs (staff_id, staff_member_id, action, target_item, details, created_at)
  VALUES (v_user, p_staff_id, 'Gia hạn hội viên', v_name, json_build_object('fee', p_fee, 'months', p_package_type, 'idempotency_key', p_idempotency_key), v_now);

  RETURN json_build_object('success', true, 'payment_id', v_payment_id);
END;
$$;

-- 4. Đổi hình thức thanh toán TM <-> CK: giữ nguyên is_verified = true
CREATE OR REPLACE FUNCTION change_payment_method(
  p_member_log_id UUID,
  p_new_method TEXT,
  p_staff_id UUID DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user UUID := require_login();
  v_log member_logs%ROWTYPE;
  v_pay payment_logs%ROWTYPE;
  v_member_name TEXT;
BEGIN
  IF NOT is_admin() THEN RAISE EXCEPTION 'Chỉ Admin mới được đổi hình thức thanh toán.'; END IF;
  IF p_new_method NOT IN ('TM', 'CK') THEN RAISE EXCEPTION 'Hình thức thanh toán không hợp lệ'; END IF;

  SELECT * INTO v_log FROM member_logs
  WHERE id = p_member_log_id AND action IN ('CREATE', 'RENEW')
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Không tìm thấy lượt đăng ký/gia hạn.'; END IF;

  SELECT * INTO v_pay FROM payment_logs
  WHERE id = NULLIF(v_log.details->>'payment_id', '')::UUID
  FOR UPDATE;
  IF NOT FOUND THEN
    SELECT * INTO v_pay FROM payment_logs
    WHERE member_id = v_log.member_id
      AND payment_type = CASE v_log.action WHEN 'CREATE' THEN 'new' ELSE 'renew' END
      AND created_at BETWEEN v_log.created_at - INTERVAL '10 seconds' AND v_log.created_at + INTERVAL '10 seconds'
    ORDER BY abs(EXTRACT(EPOCH FROM (created_at - v_log.created_at)))
    LIMIT 1
    FOR UPDATE;
  END IF;
  IF NOT FOUND THEN RAISE EXCEPTION 'Không tìm thấy khoản thu của lượt này.'; END IF;

  IF v_pay.payment_method = p_new_method THEN
    RETURN json_build_object('success', true, 'changed', false);
  END IF;

  UPDATE payment_logs
  SET payment_method = p_new_method,
      is_verified = true,
      note = concat_ws(' | ', NULLIF(note, ''), 'Đổi ' || v_pay.payment_method || ' → ' || p_new_method)
  WHERE id = v_pay.id;

  UPDATE member_logs
  SET payment_method = p_new_method,
      is_payment_verified = true,
      details = COALESCE(details, '{}'::jsonb) || jsonb_build_object(
        'payment_id', v_pay.id,
        'method_changed_from', v_pay.payment_method,
        'method_changed_at', NOW(),
        'method_changed_by', v_user)
  WHERE id = v_log.id;

  SELECT full_name INTO v_member_name FROM members WHERE id = v_log.member_id;
  INSERT INTO staff_logs (staff_id, staff_member_id, action, target_item, details, note)
  VALUES (v_user, p_staff_id, 'Đổi hình thức thanh toán', v_member_name,
          json_build_object('member_log_id', v_log.id, 'payment_id', v_pay.id, 'amount', v_pay.amount,
                            'from', v_pay.payment_method, 'to', p_new_method),
          'Đổi ' || v_pay.payment_method || ' → ' || p_new_method || ' (' || v_pay.amount || 'đ)');

  RETURN json_build_object('success', true, 'changed', true, 'payment_id', v_pay.id);
END;
$$;

COMMIT;
