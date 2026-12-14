import unittest

from app.pricing import gross_price


class GrossPriceTest(unittest.TestCase):
    def test_applies_vat(self):
        self.assertEqual(gross_price(100), 119.0)

    def test_applies_discount_before_vat(self):
        self.assertEqual(gross_price(100, discount=0.1), 107.1)

    def test_rejects_invalid_input(self):
        with self.assertRaises(ValueError):
            gross_price(-1)
        with self.assertRaises(ValueError):
            gross_price(10, discount=1.5)


if __name__ == "__main__":
    unittest.main()
