"""Leave balance calculation. Employee records used here are synthetic."""

from dataclasses import dataclass

ANNUAL_LEAVE_DAYS = 30


@dataclass(frozen=True)
class Employee:
    employee_id: str
    days_taken: int


def remaining_leave(employee: Employee, carried_over: int = 0) -> int:
    """Returns remaining leave days; never negative."""
    return max(ANNUAL_LEAVE_DAYS + carried_over - employee.days_taken, 0)
