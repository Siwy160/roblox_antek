local T = require("./TestLib")
local Scoring = require("../src/shared/Scoring")

T.describe("Scoring.stars", function()
	T.it("gives 3 stars for 2 tasks in 60 s", function()
		T.expectEq(Scoring.stars(60, 2), 3)
	end)
	T.it("gives 2 stars for 2 tasks in 100 s", function()
		T.expectEq(Scoring.stars(100, 2), 2)
	end)
	T.it("gives 1 star for 2 tasks in 1000 s", function()
		T.expectEq(Scoring.stars(1000, 2), 1)
	end)
	T.it("stays between 1 and 3", function()
		for _, e in { -5, 0, 1, 50, 500, 1e9 } do
			for n = 0, 10 do
				local s = Scoring.stars(e, n)
				T.expectTrue(s >= 1 and s <= 3)
			end
		end
	end)
end)

T.describe("Scoring.Tally", function()
	T.it("counts per user and sorts by points", function()
		local tally = Scoring.newTally()
		tally:add(1, "fire")
		tally:add(2, "fire")
		tally:add(2, "door")
		tally:add(3, "door")
		tally:add(2, "person")
		T.expectEq(tally:results(), {
			{ userId = 2, points = 3 },
			{ userId = 1, points = 1 },
			{ userId = 3, points = 1 },
		})
	end)
	T.it("is empty when nobody scored", function()
		T.expectEq(Scoring.newTally():results(), {})
	end)
end)
return nil
