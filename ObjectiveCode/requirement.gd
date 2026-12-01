class_name Requirement
#Below are a bunch of methods to make certain goals easier to code
#example, if an objective is that each blue item must be adjacent to a red item, you could do:
static func blue_next_to_red_example(grid):
	return Each(
		grid,
		Is_color.bind("Blue"),
		func(blue):
			return Any(
				grid,
				Is_color.bind("Red"),
				Is_distance.bind(blue, 1)
			)
	) #Issue may come with large items, suppose a bed is 2x3, it would try to check if each part of the bed is adjacent, not the bed as a whole
	  #TODO fix Each to include objects as a whole
	
static func test(grid): #if no two cubes are touching
	return Each(
		grid,
		Is_ID.bind(1),
		func(cube):
			return Not(
				Any.bind(
					grid,
					Is_ID.bind(1),
					Is_distance.bind(cube,1)
				)
			)
	)
	
static func _is_item_anchor(a: Array, x: int, y: int) -> bool:
	var value = a[x][y]
	return not is_instance_of(value, Item) or value.grid_origin == Vector2i(x, y)

static func Each(a:Array, parameter:Callable, fn:Callable) -> bool:
	 #For each item in a that parameter(a)==true, call fn(a). If all fn calls return true, return true
	for x in range(len(a)):
		for y in range(len(a[x])):
			if not _is_item_anchor(a, x, y):
				continue
			var item = {"x":x,"y":y,"item":a[x][y]} #This is to also provide location of items
			if(not is_instance_of(a[x][y], Item)):
				item.set("item", Item.empty())
			if(parameter.call(item)):
				if(not fn.call(item)):
					return false
	return true
	
static func Any(a:Array, parameter:Callable, fn:Callable) -> bool:
	#return true if any item in a matches the parameter and fn(item) is true
	for x in range(len(a)):
		for y in range(len(a[x])):
			if not _is_item_anchor(a, x, y):
				continue
			var item = {"x":x,"y":y,"item":a[x][y]} #This is to also provide location of items
			if(not is_instance_of(a[x][y], Item)):
				item.set("item", Item.empty())
			if(parameter.call(item)):
				if(fn.call(item)):
					return true
	return false	

static func Not(fn:Callable) -> bool:
	return not fn.call()
static func Or(fn:Callable, fn2:Callable) -> bool:
	return fn.call() or fn2.call()
static func And(fn:Callable, fn2:Callable) -> bool:
	return fn.call() and fn2.call()
static func Xor(fn:Callable, fn2:Callable) -> bool:
	return fn.call() != fn2.call()
	
static func Count(a:Array, parameter:Callable, fn:Callable) -> int:
	var count = 0
	for x in range(len(a)):
		for y in range(len(a[x])):
			if not _is_item_anchor(a, x, y):
				continue
			var item = {"x":x,"y":y,"item":a[x][y]} #This is to also provide location of items
			if(not is_instance_of(a[x][y], Item)):
				item.set("item", Item.empty())
			if(parameter.call(item)):
				if(fn.call(item)):
					count+=1
	return count
static func Sum(a:Array, parameter:Callable, fn:Callable) -> int:
	var total : int = 0
	for x in range(len(a)):
		for y in range(len(a[x])):
			if not _is_item_anchor(a, x, y):
				continue
			var item = {"x":x,"y":y,"item":a[x][y]} #This is to also provide location of items
			if(not is_instance_of(a[x][y], Item)):
				item.set("item", Item.empty())
			if(parameter.call(item)):
				var r = fn.call(item)
				if(typeof(r) == 2):
					total += r
	return total

static func Is_Equal(fn:Callable, c:int) -> bool:
	return fn.call() == c

static func String_Equal(fn:Callable, s:String) -> bool:
	return fn.call() == s
	
static func Greater_than(fn:Callable, c:int) -> bool:
	return fn.call()>c
	
static func Less_than(fn: Callable, c:int) -> bool:
	return fn.call() < c

static func Distance(a : Dictionary, b : Dictionary) -> int:
	var a_item: Item = a.get("item")
	var b_item: Item = b.get("item")
	var a_size := a_item.get_rotated_footprint() if a_item != null else Vector2i.ONE
	var b_size := b_item.get_rotated_footprint() if b_item != null else Vector2i.ONE
	var a_left: int = a.get("x")
	var a_top: int = a.get("y")
	var b_left: int = b.get("x")
	var b_top: int = b.get("y")
	var dx := maxi(0, maxi(a_left - (b_left + b_size.x - 1), b_left - (a_left + a_size.x - 1)))
	var dy := maxi(0, maxi(a_top - (b_top + b_size.y - 1), b_top - (a_top + a_size.y - 1)))
	return dx + dy
	
static func Price(a: Dictionary) -> int:
	return a.get("item").price
	
static func Is_distance(a,b, d) -> bool:
	return Distance(a,b)==d
	
static func Within_distance(a,b,d)->bool:
	return Distance(a,b)<=d
	
static func Is_color(a : Dictionary, color : String) -> bool:
	return a.get("item").color==color

static func Is_ID(a: Dictionary, id: int) -> bool:
	return a.get("item").id==id
	
static func Is_Type(a: Dictionary, t: String) -> bool:
	return t == a.get("item").item_type

static func any(a) -> bool:
	return true #in case anything works
