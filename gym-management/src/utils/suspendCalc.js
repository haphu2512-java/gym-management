// Quy định bảo lưu: miễn phí tối đa 30 ngày.
// Quá 30 ngày, số ngày quá hạn sẽ bị trừ trực tiếp vào số ngày tập còn lại (tối thiểu về 0).
export const SUSPEND_FREE_DAYS = 30;

function toLocalDateStart(dateInput) {
  if (!dateInput) return null;
  if (dateInput instanceof Date) {
    return new Date(dateInput.getFullYear(), dateInput.getMonth(), dateInput.getDate());
  }
  const str = String(dateInput).split('T')[0];
  const parts = str.split('-').map(Number);
  if (parts.length !== 3 || parts.some(Number.isNaN)) return null;
  return new Date(parts[0], parts[1] - 1, parts[2]);
}

export function calculateSuspendReactivation(suspendedAt, remainingDays, now = new Date()) {
  const originalDays = Math.max(0, Number(remainingDays || 0));
  const start = toLocalDateStart(suspendedAt);
  const today = toLocalDateStart(now);

  if (!start || !today) {
    return {
      suspendedDays: 0,
      overdueDays: 0,
      effectiveDays: originalDays,
      originalDays,
      isOverdue: false,
    };
  }

  const diffMs = today.getTime() - start.getTime();
  const suspendedDays = Math.max(0, Math.round(diffMs / 86400000));
  const overdueDays = Math.max(0, suspendedDays - SUSPEND_FREE_DAYS);
  const effectiveDays = Math.max(0, originalDays - overdueDays);

  return {
    suspendedDays,
    overdueDays,
    effectiveDays,
    originalDays,
    isOverdue: overdueDays > 0,
  };
}
