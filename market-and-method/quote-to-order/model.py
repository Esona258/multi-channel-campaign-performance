"""XYZ Print | Fictional campaign. Currency inputs are whole ZAR."""
from fractions import Fraction
from math import ceil

def campaign(orders, *, quotes=500, spend=10000, price=800, margin_pct=20, change_cost=0):
    """One completed order per converted quote. No fixed overhead allocation."""
    if not all(type(x) is int for x in (orders, quotes, spend, price, margin_pct, change_cost)):
        raise TypeError("Use integer counts, rand and margin percentage.")
    if not (0 <= orders <= quotes and quotes > 0 and price > 0 and
            spend >= 0 and change_cost >= 0 and 0 < margin_pct <= 100):
        raise ValueError("Check volumes, costs, price and margin.")
    revenue = orders * price
    unit = Fraction(price * margin_pct, 100)
    threshold = ceil((spend + change_cost) / unit)
    return dict(conversion=Fraction(orders, quotes), revenue=revenue,
                roas=Fraction(revenue, spend) if spend else None,
                contribution=unit * orders, net=unit * orders - spend - change_cost,
                threshold=threshold, feasible=threshold <= quotes)

def verify():
    base = campaign(50)
    assert base['revenue'] == 40000 and base['roas'] == 4
    assert base['contribution'] == 8000 and base['threshold'] == 63
    assert [campaign(n)['net'] for n in (50,62,63,75)] == [-2000,-80,80,2000]
    assert campaign(63)['conversion'] - base['conversion'] == Fraction(26,1000)
    assert campaign(50, margin_pct=15)['threshold'] == 84
    assert campaign(50, change_cost=1000)['threshold'] == 69
    assert not campaign(50, quotes=60)['feasible']
    assert campaign(0, spend=0)['roas'] is None
    assert 10 * 2400 + 7550 == 31550  # Separate demo transaction in cents

if __name__ == '__main__':
    verify()
    print('Orders | Conversion | Contribution after ads')
    for n in (50,62,63,75):
        row = campaign(n)
        print(f"{n:6} | {float(row['conversion']):9.1%} | R{float(row['net']):,.2f}")
    print("Break-even order count:", campaign(50)['threshold'])
