## version 202611300121

## Main landscape type

### Passable

    - FLAT
    - HILL

### Not passable

    - MOUNTAIN
    - LAKE
    - SEA
    - SWAMP
    - RIVER

## Additional landscape modifier (should be displayed on top of main landscape type)

    - FORD make a passage over RIVER
    - BRIDGE make a passage over RIVER
    - TUNNEL make a passage over MOUNTAIN
    - TUNNEL make a passage under RIVER
    - MOUNTAIN PASS make passage over MOUNTAIN
    - SWAMP PASS make passage over SWAMP

## River

    - RIVER exist only on the edge of hex tiles (except LAKE or SEA)
    - RIVER can start on from the MOUNTAIN, HILL or SWAMP tile
    - RIVER can finish in LAKE, SEA or another RIVER
    - RIVER should be displayed with double width line with blue color
    - RIVER crossable only via FORD, BRIDGE or TUNNEL