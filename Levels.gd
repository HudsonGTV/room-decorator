class_name Levels
const LEVELCOUNT = 10
static func get_level(l : int) -> Dictionary: #{time,levels: Array of Callables for Objectives, Array of Descriptions}
	var r = Requirement
	match(l):
		1:
			return {"time":60, "funcs":[
				func(grid):return r.Greater_than(r.Sum.bind(grid, r.Is_Type.bind("Lighting"), r.Price.bind()), 120),
				func(grid):return r.Each(grid,r.Is_Type.bind("Lighting"),func(light): return r.Any(grid, r.Is_Type.bind("Desk"),r.Is_distance.bind(light, 1))),
				func(grid):return r.Each(grid,r.Is_Type.bind("Desk"),func(desk):return r.Greater_than(r.Count.bind(grid,r.Is_ID.bind(0),r.Is_distance.bind(desk, 1)),1))
			], 
			"descriptions":["Total cost of lighting must be at least 120 Comet Cash", "Each light must be adjacent to as least 1 desk", "Each desk must have at least two emptty adjacent squares"]}
		2:
			return {"time":60, "funcs":[
				func(grid):return r.Each(grid,r.Is_Type.bind("Bed"),func(bed):return r.Each(grid,r.Is_Type.bind("Bed"),r.Within_distance.bind(bed, 2))),
				func(grid):
					return r.Less_than(r.Sum.bind(grid,
						r.Is_Type.bind("Bed"),
						func(bed)->int:
							return r.Sum(grid,
								r.Is_Type.bind("Carpet"),
								r.Distance.bind(bed)
							)
					), 20),
				func(grid):
					return r.And(r.Is_Equal.bind(r.Count.bind(grid, r.Is_Type.bind("Carpet"), r.any.bind()), 3), r.Is_Equal.bind(r.Count.bind(grid, r.Is_Type.bind("Bed"), r.any.bind()), 4))
			],
			"descriptions":["All beds must be within 2 squares of each other", "The sum of distances from each bed to each carpet must be less than 20", "There must be exactly 3 carpets and 4 beds"]}
		_:
			return {"time":0, "funcs":[], "descriptions":[]}
	
