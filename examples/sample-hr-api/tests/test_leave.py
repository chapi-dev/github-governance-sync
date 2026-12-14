import unittest

from hr.leave import Employee, remaining_leave


class RemainingLeaveTest(unittest.TestCase):
    def test_counts_carried_over_days(self):
        self.assertEqual(remaining_leave(Employee("E-0001", days_taken=12), carried_over=3), 21)

    def test_never_negative(self):
        self.assertEqual(remaining_leave(Employee("E-0002", days_taken=45)), 0)


if __name__ == "__main__":
    unittest.main()
