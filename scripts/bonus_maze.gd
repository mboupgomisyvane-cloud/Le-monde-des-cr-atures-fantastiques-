extends RefCounted
## Deterministic perfect maze. Row 0 faces the woodland, last row faces the farm.
const W:=15
const H:=13
const CELL:=5.4
const NORTH:=1
const EAST:=2
const SOUTH:=4
const WEST:=8
const STEP:=[Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
const BIT:=[NORTH,EAST,SOUTH,WEST]
const ENTRY:=Vector2i(7,0)
const EXIT:=Vector2i(7,H-1)
var walls:PackedInt32Array
var route:Array[Vector2i]=[]
var rng:=RandomNumberGenerator.new()

func _init()->void:
    # Select a deterministic maze with a substantial path and no disconnected cells.
    for seed_value in range(20801,20999):
        _generate(seed_value)
        route=path(ENTRY,EXIT)
        if route.size()>=70:break
    walls[_idx(ENTRY)] &= ~NORTH
    walls[_idx(EXIT)] &= ~SOUTH

func _idx(p:Vector2i)->int:return p.y*W+p.x
func valid(p:Vector2i)->bool:return p.x>=0 and p.x<W and p.y>=0 and p.y<H
func wall(p:Vector2i,side:int)->bool:return (walls[_idx(p)] & BIT[side])!=0

func _generate(seed_value:int)->void:
    rng.seed=seed_value
    walls.resize(W*H)
    walls.fill(15)
    var seen:Dictionary={ENTRY:true}
    var stack:Array[Vector2i]=[ENTRY]
    while not stack.is_empty():
        var p:Vector2i=stack.back()
        var options:Array[int]=[]
        for i in range(4):
            var q:Vector2i=p+STEP[i]
            if valid(q) and not seen.has(q):options.append(i)
        if options.is_empty():
            stack.pop_back()
            continue
        var direction:int=options[rng.randi_range(0,options.size()-1)]
        var dest:Vector2i=p+STEP[direction]
        walls[_idx(p)] &= ~BIT[direction]
        walls[_idx(dest)] &= ~BIT[(direction+2)%4]
        seen[dest]=true
        stack.append(dest)

func path(start:Vector2i,end:Vector2i)->Array[Vector2i]:
    if not valid(start) or not valid(end):return []
    var queue:Array[Vector2i]=[start]
    var parents:Dictionary={start:start}
    var index:=0
    while index<queue.size():
        var p:Vector2i=queue[index]
        index+=1
        if p==end:break
        for i in range(4):
            var q:Vector2i=p+STEP[i]
            if valid(q) and not wall(p,i) and not parents.has(q):
                queue.append(q)
                parents[q]=p
    if not parents.has(end):return []
    var result:Array[Vector2i]=[end]
    var point:=end
    while point!=start:
        point=parents[point]
        result.push_front(point)
    return result

func center(p:Vector2i)->Vector3:return Vector3((p.x-(W-1)*.5)*CELL,0,((H-1)*.5-p.y)*CELL)
func cell(pos:Vector3)->Vector2i:return Vector2i(clampi(roundi(pos.x/CELL+(W-1)*.5),0,W-1),clampi(roundi((H-1)*.5-pos.z/CELL),0,H-1))
