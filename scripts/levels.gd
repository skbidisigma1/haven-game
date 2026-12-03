extends RefCounted
# The campaign. Each level is a code from the in-game Level Maker's Share button.
# To add a level: build it in the Level Maker, press Share, and paste the code as a new line.
# The order here is the order in the game.

const CODES := [
	"ZB1:eJwtjkELwjAMhf9KyDmOgtvEnb178TZ2qNqywdqMtCJU/O+2q5c8XvjyXj74xGGcCGcc8DYbuBvtwOp1DWCFHcS8i7wdVmNjA1dvwC0iLBBf4gMsEfRDOIQdFGbXIKHPYRfhDRJ7kz3njhHrIdK5V9QqRYpyTzB1TvkHKVh36qlr293b+puEqu8qqWAl4KhUwdIfSzv2/QHIM0Bf",  # Drop zone
	"ZB1:eJx9j0GuwjAMRK9ieW1VaUv7AzvOADvURaApjSip5BQhirg7ToP4Oza2M36TkZ/Y4ubQEPa4wS2wDdbwqbcMLkCYjG+dP4PzMPUWQm+6KYP9jT0INjwoyrKLgjkb5zMk9PLTLpJwHMbTxbaijRJywKtjHhlJlwVVfzUp6swQbKoN/QPrWv0G4rJQivKy+iAT3+wiVyKXmWrkJo6ptdK00undpVs5pH5PbV6wFeXrQjIiX2gtU6701zp/rPNifb0B/7Nb/g==",  # Shaft blocked
	"ZB1:eJx9kEGOgzAMRa9ieW0hJwQIvUA3MydALJgWhkg0qUIQaqvefUJAml0Xjq2f97+cvPCKp6YlHPGEZweTW2Ewfg4EYewtXCZz+8ng29grrKO5jLB2D3i4BcLiLXRhwyC4e4aENmZ8OfubmOUeFRfDG7wZ751H0qKkoiqJaeimud/Plv6BWqnPgOBKfiYUM+WxVHEQwS896UOVGbfxsX5bS9SSYkWzYK2pEDJdDft/+Hnv696emyPXKmHUVKwolxynuuSUsjGH9Zms7z/8hGUH",  # Long way up
	"ZB1:eJx9j7sOgzAMRX8l8myhQMOrY6cu/QLEQCEIxCOSkwqJqv9eE1p1aNXJ8b3nOvYdGjgWJUIHR7j0RIasWAwNwszialwn2qrWNhDn3gnXadZGpxt2tWjJTF5jTJOwfaMDQJh50qmqBy9wb/iDAiY/GzBOEzxEElWMjm4a22q0usQPkIWJh+RufQO5Uv+BUKbRD4KPpG2VzVEq8327H092r8te1jcW5hEPzhK1rcyvUEYKlZRbdn1lV599PAEuv2JV",  # Back side
	"ZB1:eJxtjsEOgjAMhl+l6bkhYwKCRw8+gTfCAWUEImxmG5pgfHfLpjcv/b80f7/0hR0e6oZwwAOeBwXuPo3eKwtO6c6B0Qouqp0ZoNUd+MVqx2T8oGwCR04Y2ocCb+BqFu0TJNTsOhl7YzRsr/EnRSrTgvJ9QYL6dnIqzoZqnEdrDReqLPtT4AftZkpFWdJOirDo4+fWxXzGWLdekZGUGXsZ8lQGEOGQ6qoQlMtyU6xfxRoU7w99Rk/y",  # Fork
	"ZB1:eJxtj8FuwyAMhl/F8tmrEkYY7UvssN2iHmgCChKBCZiiZdq7z0k6aYdebJC+z7/9jSNe+ivhhBd8+wi+Qp0s3KyZIUXwtcBivsAMOZVygtdoYTLBwRD8fCu0w4lLhmjtWMCA89EEqJ85npAw8tj3JT05M9iR/4nTepx9zikjKa2pe1HUkDOh2KNeqceybVItI7pVj5G/GWcpHwB8Ud6i2oYjpNRsnFVDolP8UmyoZmfccX0uR1+Otm5q1woSQjKvn8W/GXd1vavrrv78AkDeYcc=",  # Two-faced
	"ZB1:eJxlj0FuwyAQRa8yYj2KMAZMcoBeoIsuoiyIQ2SrNkiAG9VV794BWlVVJQRff96fGT7YjZ3OF2QTO7EXuywJxi1DnhzEEFaYfQ6wWO/SAZ7CFiFv0ScE62/g3lx8r0WYbAILe1ivszswZJ66PT/mPE5XO76SEWjKma1zjCEy1EpjN2gUA8e7XZJr9wV/EdWJihz/EdHZMVeEyrIX+Jegv8QyrOPGoBKGIkddRanc229jau+jkZyj1BIFHVMCohiD+DEI3AtIGqXkBMiuLC9Iacr1unhG1XVIdZw81ZTh2EtZIqQUqdLse4u9bvH5BTN+bcI=",  # Switchback
	"ZB1:eJx9ULtuwzAM/BWCMxFItuzKWfML3YwMSk3DBhyroFQEddF/LxUnU4sufIh3x6O+cMBjfyac8IivE8MlLpkHSO/LnDMLJF6HBBcOV40xT3ALn+kAp5DfJuCgIa7K4jEKw5xByhsnCFolDqKNHJBwVf2TxJTGWVj7qGt7fK5Bal5aqitDrqEsH0xjWBKfqcfrLBIV4G1L1jky++g3oNPhvwBrmr8k9HgpZoqDxjtlWON9MaNl68g5f8eM+0dJ2vNtT9uT6upK8eWExpbK19VDo2sN2a4qIttDZLuLfP8AvPVyaw==",  # Crossfire
	"ZB1:eJxtj88OgjAMxl9l6bkhA8sEzr6B3ggHiCMQwZkNxWB8dzv+JB64rL903/e1/cAVsrxAaCCDy2iEe3TtMGjrULj2LSbTV612gTibXotKl70TTfnSYmBpU1qGRovR2FsACHcOOZln1XHbzpWbhgfksOUCqiTB+KhQYl12Ti9vgf+SJFT7kr611rAgJdoR8BnWDztEEklKNoSSh3n0X/VyqXVLHZcyeYei1eCtUayYUrWRIo4LPRHx6kRMCTs8+YA1d5pzvz/9LmN2",  # Double trouble
	"ZB1:eJx9kMFOwzAMhl/Fytma0iwt2V4BjtyqHcLqKJVKOzkBtCLeHacZggPayb/i///s+FMN6tifUEV1VM+RIEUfMowJ/MTkhyukyzTmHTwSXYDeia/wwn4+R1hCgCwJpkSez5E47RSqWUBPPmVI2c+DPCwyoFcbJhMr7CzunUXbYuY3wuCnRCf862g7jY21qGvz1/I6Mi8F4dx9w0Gadw2Nbrt/HHIILus2WibIlhLZpGwk8qFzaF1RRtLG2M0f6gE51fpRy1owe6NvlBItAewP8rkKkUNUYe3PhEYbebSugNcbeN3AX98I8Xxp",  # Last stand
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
