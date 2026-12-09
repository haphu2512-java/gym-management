-- ============================================================
-- Quy định bảo lưu tối đa 30 ngày (09/12/2026)
-- Nếu hội viên quay lại kích hoạt sau hơn 30 ngày bảo lưu,
-- số ngày quá hạn (so_ngay_bao_luu - 30) sẽ bị trừ trực tiếp
-- vào số ngày tập còn lại (remaining_days), tối thiểu về 0.
-- ============================================================

BEGIN;

CREATE OR REPLACE FUNCTION reactivate_member(
  p_member_id UUID,
  p_staff_id UUID,
  p_shift_id UUID,
  p_reactivated_at DATE DEFAULT NULL,                  -- không dùng: lấy local_today()
  p_created_at TIMESTAMP WITH TIME ZONE DEFAULT NULL   -- không dùng: lấy NOW()
)
RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user UUID := require_login();
  v_today DATE := local_today();
  v_suspended_at DATE;
  v_days INT;
  v_suspended_days INT;
  v_overdue_days INT;
  v_effective_days INT;
  v_new_end DATE;
  v_note TEXT;
BEGIN
  PERFORM 1 FROM members WHERE id = p_member_id FOR UPDATE;

  IF EXISTS (SELECT 1 FROM members WHERE id = p_member_id AND suspended_at IS NULL) THEN
    RETURN json_build_object('success', true, 'new_end', (SELECT end_date FROM member_current_status WHERE id = p_member_id), 'message', 'Already active');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM shifts WHERE id = p_shift_id AND status = 'open') THEN
    RAISE EXCEPTION 'Ca làm việc không tồn tại hoặc đã đóng.';
  END IF;

  SELECT suspended_at, COALESCE(remaining_days, 0)
  INTO v_suspended_at, v_days
  FROM members
  WHERE id = p_member_id;

  v_suspended_days := GREATEST(0, (v_today - v_suspended_at));
  v_overdue_days := GREATEST(0, v_suspended_days - 30);
  v_effective_days := GREATEST(0, v_days - v_overdue_days);
  v_new_end := v_today + v_effective_days;

  IF v_overdue_days > 0 THEN
    v_note := 'Kích hoạt lại sau bảo lưu (bảo lưu ' || v_suspended_days || ' ngày, quá ' || v_overdue_days || ' ngày, còn ' || v_effective_days || '/' || v_days || ' ngày)';
  ELSE
    v_note := 'Kích hoạt lại sau bảo lưu';
  END IF;

  UPDATE members SET suspended_at = NULL, remaining_days = 0 WHERE id = p_member_id;

  INSERT INTO member_logs (member_id, staff_id, staff_member_id, action, package_type, start_date, end_date, note, created_at)
  VALUES (p_member_id, v_user, p_staff_id, 'REACTIVATE', NULL, v_today, v_new_end, v_note, NOW());

  INSERT INTO staff_logs (staff_id, staff_member_id, action, target_item, details, created_at)
  VALUES (
    v_user,
    p_staff_id,
    'Kích hoạt lại hội viên',
    (SELECT full_name FROM members WHERE id = p_member_id),
    json_build_object(
      'days', v_days,
      'suspended_days', v_suspended_days,
      'overdue_days', v_overdue_days,
      'effective_days', v_effective_days,
      'new_end', v_new_end
    ),
    NOW()
  );

  RETURN json_build_object(
    'success', true,
    'new_end', v_new_end,
    'suspended_days', v_suspended_days,
    'overdue_days', v_overdue_days,
    'effective_days', v_effective_days
  );
END;
$$;

COMMIT;
