extends RefCounted
# The campaign. Each level is a code from the in-game Level Maker's Share button.
# To add a level: build it in the Level Maker, press Share, and paste the code as a new line.
# The order here is the order in the game.

const CODES := [
	"ZB1:eJwtjs0KwjAQhF9l2fNSgqY/9OzNRyg9BLttCpqUTUSM+O62iZcdZviYnQ9O2A8jocUeL2IWMG6C+BQH0TI8VhEvED3YNeZkEWYH/OZQwZV5y6FwYCM3ywLBzFwhoct9foPkHe/e728GLH1IbdPRqetI0Wzugcsd9xlyYHXbUK119nOZJ6Hoq0g6MK0UnZU6sPTHUsa+P5u1QVs=",  # Drop zone
	"ZB1:eJx9kL1uxCAQhF9lRb2yHP6OXJsqdcqTC8fgGJnACXAsOcq7B/BJ6dIwMHyzI/gmmlxvA5KFXMmLs9MKeTFwt18hQw6Qt+jB5g5eM6TdmHsCHXbfoDhaB6PXsDY/mtmZKVv/AXqLVSqUlpA7gsSX+W/LOGd4d2FajS5eKNU38mljDJGgYhTFRWKP8+iSOdcB/4Bn2f8P1EvaK+TiQeS4meZypZB2VAzlpbG2XgRFJlU7z+cPxHTqfspRsac6kfNSwphEJmjZUcpLg6zR4xE9WvTnFy3TZE4=",  # Shaft blocked
	"ZB1:eJx9kEGOwyAMRa9isbYqoJCSnmFuEGVBG9pESkkERNF0NHevgUqzmi4A6/t9f+QfNrBz1yMb2Zl9uQRpdHBx9gE3O8+w2lilOE+DC5hrD1ebriNMKUIkdbffVOzOrWD9AGkLnnqwrQeGzOexi78DUSSRslBexx5TCEtgaESDuuHIkfKiq3ePf0Cr1GdAcE0jTs3/xNEoPHKFSr+JFDaHhvOiyoPUPS0g5H+JViIdcgtuDGohS+tWdxRifff6PLMjJ2cMu5MqMVS10pQpmXlbn8X6+wI9imyG",  # Long way up
	"ZB1:eJx1UM1qwzAMfhWhsyiO47RZj3uG3koPXq0sYWkMsktZxt59cjzYpTuJT9+f7C8MeDxfCEc84mlkeItz5gC3SSQK+FnYh0/Id1kS5MKzv4FM72PewUm3MGUI8bEoMUThAtVyHbnKhRN7USg7JFy05NVfPyBNgRVH7T5j7ULqDntqrSHXUZY70+DnxBf6E7x0lmxryVTqicC5LeVfQWMO9olC3y/llMb0htrGbouhfoykOh91rEVXEmyz1+RezykGUq/pyTlTvOuvd9283z8eVmzC",  # Back side
	"ZB1:eJxljzFuwzAMRa9CcCYCRXbsIFuXXqCjkUGpaUuIIwWUigAucvfQdjN1Ib/Er/fFX+zx1J0JPZ7wA/J9CqWwwJX5niFFhgu7G4wpxBFyERdGX3bwxbGHUDJcxMVvDxMPhaB4jlB+RIt35T3r0yPukDBqwmeSq8qkmR2+w5Baa6iuLBka3JR5q2fq8BZEkhpsfST7z6DfloXUWqrMcT0O2zaSt/7Y2ry4Dm1Ddt8odlEHa1RVVbM+pW6vd3VtFsj8B5lXyPMF/xFXzA==",  # Fork
	"ZB1:eJxtj91qwzAMRl9F6FobXhI7Tp+jd6EXTm0vgdYuSkogo+9eJVkpjN3oB875hH7Q46E9EfZ4wOOdE/Dw3U8E4+0yTJBjBAddcFe432bHnsAlD2OQMvUBomPo2KVzDz7P6RMJ0xo054/ozsHLniW/xevAnBnJWEu6sKQoussY9nqiFrd7UxCkrg2V/yGvjMZWAqg/gPzA66kvZRVVpRGjbgrSlZVJS6bWxQbF/WEe9z7vbVldI9hbLTa1MUpC1Kouv+qyqY8natpdCw==",  # Two-faced
	"ZB1:eJxlT9GKwyAQ/BXxea+oUWP7DffWx9IHLzGNXFqLsRRa+u+3q4WDOxAdZmdmxycf+e5wBD7zHf8MU2E53UpgcWVrKBu2X+IYWJkDu12vIX/keJoLO8ecU2YL6Utigy/DXEVj9Kd08cuGA79g4v4ecfTlh28kEm468OblsO0sSKNAwOSXNbT7CL8C5RxIK0C6f5Ic/FBIY3oLuvsbgt/JtEsKjDDKoWVrK6DJ1D6c1/bem1II0FaDwiMEGhQRvaqEq8YHCakULkSBlhZUT8iir7Nkcsa+p1Igp3VF2L9zBDUigySFvVs8aovXD3QDb1U=",  # Switchback
	"ZB1:eJx1UM1uwyAMfhXE2apIQlLS616ht6iHVMASiUJliCJl2rvPwLrLtgMy2N+f+eCaX6Yb8IVf+HUx7B5cMprFp1tTMsii8Tqyu5kfkeH6viQ2e8102P2JXTf0LBHJzlggbHuWce65sNeeMzadOHBPDm8YYrQrGnoHMp74y4hDfx6gawXIHhJuBuzsornBxB8rYiCAagZoxhZEHf0GnInd0/kX0IhB/iFB62MOkxP0ShKjEUrlMHQdB5CtLBhbvwpjrXstx4vajS3hywoqM1XX/miIbJtFjm+Ro4h8fgE4WHKj",  # Crossfire
	"ZB1:eJxlUMFuwyAM/RWLs1U5QJOs5/3Bdqt6IA2MSFmoHKJKnfbvM6GHabvwHrbfe4YvNarT+YIqqpN6u81ThtmHDHH6iLDdwC0jsPAMwXGOnmFM9+UA7xsvIPdnc2C3XCMMPiT2te5X7/gqioNCtYj7a9qGWZq8oxSTJJ/VWkKzZ4VWW9RNi4TBzauv5wV/j3SmxSPZ/yOfE3OSgYaoR9P9NZEHckkzmtASiaKhvt9paYX6B7xWvFd4FEUjadpoURRtZS0RGt0LK/tUv5eymbXCjl1lxeFp/NiNv38A+v1sxw==",  # Double trouble
	"ZB1:eJx1kMFugzAMhl/FytmqQkhC2mfYbbtVPYQSRrUWkBOGxrR3nwOdth16shX///c7/hSNOBxPKDpxEM/j9ZIgdQHo8tolqIO/wTTOnpodvEzUQz2kDoYpBVqHEZph7sH3DbyFMG7WEIOncxcoZiUMLYT3QB9Qk+/P3U6g6DnryccEMbGVHwbe4Shijme0QFNZLI1CbTDRFLD11xhO+FdSSY1KO5Tb8FdyuxANLLDOodEai9I8kmhj0XDMQ8ae91As+i/ga1FeuJAcUWrJjrywsY67yjrUTnOXjdrJVd5uR6a41XkrS6Zkq1LZ4KREVVju9oW6gwspf3iaf6urPM6nYVsmL3fyspK/vgEl34nS",  # Last stand
]

# Decoded once, then reused (all() gets called a lot).
static var _cache: Array[Dictionary] = []

static func all() -> Array[Dictionary]:
	if _cache.is_empty():
		for i in CODES.size():
			var level := LevelCode.decode(CODES[i])
			if level.is_empty():
				push_error("Level %d's code didn't decode. Was the whole code pasted?" % (i + 1))
				continue
			_cache.append(level)
	return _cache
