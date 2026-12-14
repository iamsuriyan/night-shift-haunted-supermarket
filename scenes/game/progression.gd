class_name Progression
extends RefCounted
## Wage and difficulty curves. All money in cents.


## Your pay for a survived night: a base that rises with seniority,
## plus a 25% cut of anything taken above quota (the store rewards greed).
static func wage_for(night: int, earned: int, quota: int) -> int:
	var base := 2500 + night * 400
	var bonus := maxi(earned - quota, 0) / 4
	return base + bonus
