"""Pricing rules for the sample platform service."""

VAT_RATE = 0.19


def gross_price(net: float, discount: float = 0.0) -> float:
    """Returns the gross price after applying a discount (0-1) and VAT, rounded to cents."""
    if net < 0:
        raise ValueError("net price must not be negative")
    if not 0 <= discount <= 1:
        raise ValueError("discount must be between 0 and 1")
    return round(net * (1 - discount) * (1 + VAT_RATE), 2)
