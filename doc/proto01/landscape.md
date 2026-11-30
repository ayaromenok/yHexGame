#202611300158

## Main landscape type

### Passable land

    - FLAT (color green)
    - HILL (color light green)

### Not passable

    - MOUNTAIN (color white)
    - LAKE (color blue)
    - SEA (color dark blue)
    - SWAMP (color dark green)
    - RIVER (color blue)

## Additional landscape modifier (should be displayed on top of main landscape type/hexagon tile)

    - TUNNEL make a passage over MOUNTAIN (color )
    - MOUNTAIN PASS make passage over MOUNTAIN (color dark grey)
    - SWAMP PASS make passage over SWAMP (color light brown)

## River

    - RIVER exist only on the edge of hex tiles (except LAKE or SEA)
    - RIVER can start on from the MOUNTAIN, HILL or SWAMP tile
    - RIVER can finish in LAKE, SEA or another RIVER
    - RIVER should be displayed with double width line with blue color
    - RIVER crossable only via FORD, BRIDGE or TUNNEL

## River passage (cross river at 90 degree)

    - FORD make a passage over RIVER (color light blue)
    - BRIDGE make a passage over RIVER (color light grey)

## Cities

    - CITY start in 1 tile (color grey)
    - CITY can grow up to 2 tiles in any direction
    - CITY can not be placed in 6 tiles from another CITY

## Roads

    - ROAD connect CITY to another CITY (color brown)
