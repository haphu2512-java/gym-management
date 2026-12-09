import { describe, expect, it } from 'vitest';
import { calculateSuspendReactivation, SUSPEND_FREE_DAYS } from './suspendCalc';

describe('calculateSuspendReactivation', () => {
  it('giữ nguyên số ngày tập khi bảo lưu không quá 30 ngày', () => {
    const res = calculateSuspendReactivation('2026-11-14', 20, new Date(2026, 11, 9)); // 25 ngày
    expect(SUSPEND_FREE_DAYS).toBe(30);
    expect(res.suspendedDays).toBe(25);
    expect(res.overdueDays).toBe(0);
    expect(res.effectiveDays).toBe(20);
    expect(res.isOverdue).toBe(false);
  });

  it('trừ đúng số ngày quá 30 ngày vào số ngày tập còn lại', () => {
    const res = calculateSuspendReactivation('2026-11-04', 20, new Date(2026, 11, 9)); // 35 ngày
    expect(res.suspendedDays).toBe(35);
    expect(res.overdueDays).toBe(5);
    expect(res.effectiveDays).toBe(15);
    expect(res.isOverdue).toBe(true);
  });

  it('trừ về tối thiểu 0 ngày khi số ngày quá >= số ngày tập còn lại', () => {
    const res = calculateSuspendReactivation('2026-10-15', 20, new Date(2026, 11, 9)); // 55 ngày
    expect(res.suspendedDays).toBe(55);
    expect(res.overdueDays).toBe(25);
    expect(res.effectiveDays).toBe(0);
    expect(res.isOverdue).toBe(true);
  });
});
