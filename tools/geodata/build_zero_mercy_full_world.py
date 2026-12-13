#!/usr/bin/env python3
"""ZERO MERCY deterministic full-world fictional cyberpunk tile generator.
6,480,000 logical tiles; 25,313 batches of 256 (last batch 128).
Not real OSM or measured DEM. 9K is a rendering target, not included textures.
"""
import argparse, gzip, json, math, random
from pathlib import Path
COLS, ROWS, BATCH = 3600, 1800, 256
TOTAL = COLS * ROWS
BATCHES = math.ceil(TOTAL / BATCH)
STYLES = ["megatower","arcology","residential_stack","holographic_market","industrial_foundry","data_center","transit_hub","rooftop_garden"]
ROADS = ["elevated_motorway","multi_lane_avenue","street","service_lane","pedestrian_skybridge"]

def make_tile(i):
    if not 0 <= i < TOTAL: raise ValueError("tile ID out of range")
    r = random.Random(((i+1)*2654435761) & 0xffffffff)
    x,y=i%COLS,i//COLS
    w,s=-180+x*0.1,-90+y*0.1
    district=r.choices(["megacity_core","high_density","industrial_belt","suburban_arcology","wilderness_edge"],[30,35,20,12,3])[0]
    density={"megacity_core":1.0,"high_density":.82,"industrial_belt":.72,"suburban_arcology":.48,"wilderness_edge":.18}[district]
    roads=[]
    for n in range(max(2,int(r.randint(4,12)*density))):
        k=r.choices(ROADS,[12,30,32,18,8])[0]
        roads.append({"id":n,"kind":k,"axis":r.choice(["north_south","east_west","diagonal"]),
          "lanes":{"elevated_motorway":6,"multi_lane_avenue":4,"street":2,"service_lane":1,"pedestrian_skybridge":0}[k],
          "elevated":k in ("elevated_motorway","pedestrian_skybridge"),"tunnels":r.random()<.22,"neon":True})
    buildings=[]
    for n in range(max(3,int(r.randint(28,90)*density))):
        floors=r.choices([2,5,12,24,40,65,90,120],[3,8,16,22,22,16,9,4])[0]
        buildings.append({"id":n,"u":round(r.random(),5),"v":round(r.random(),5),
          "footprint_m":[round(r.uniform(18,110),1),round(r.uniform(18,110),1)],
          "floors":floors,"height_m":round(floors*r.uniform(3.2,4.4),1),
          "style":r.choices(STYLES,[22,14,18,12,12,10,8,4])[0],
          "facade":r.choice(["dark_glass","titanium","ceramic_composite","carbon_fiber"]),
          "neon":r.choice(["cyan_magenta","violet_blue","amber_red","ice_white"]),
          "holograms":r.random()<.72,"roof":r.choice(["antenna_farm","helipad","HVAC","solar_array","drone_port"])})
    trees_n=r.randint(0,5) if district!="wilderness_edge" else r.randint(3,10)
    trees=[{"u":round(r.random(),5),"v":round(r.random(),5),"kind":r.choice(["urban_ginkgo","neon_bamboo","engineered_pine"])} for _ in range(trees_n)]
    props=[{"kind":r.choice(["street_terminal","drone_dock","vending_pod","camera","billboard","charging_pylon","vent_stack","street_light"]),"u":round(r.random(),5),"v":round(r.random(),5)} for _ in range(r.randint(8,24))]
    return {"tile_id":i,"grid_x":x,"grid_y":y,"bounds_wsen":[round(w,4),round(s,4),round(w+.1,4),round(s+.1,4)],
      "seed":((i+1)*2654435761)&0xffffffff,"source":"ZERO_MERCY_FICTIONAL_GAME_DATA",
      "is_real_osm":False,"is_measured_dem":False,"district":district,"density":density,
      "visual_target":"9K_cinematic","pbr":True,"volumetric_lighting":True,
      "terrain":{"kind":"synthetic_gameplay_heightfield"},"roads":roads,"buildings":buildings,"trees":trees,"street_props":props}

def write_batch(index,out):
    if not 0 <= index < BATCHES: raise ValueError(f"batch index must be 0..{BATCHES-1}")
    start=index*BATCH; end=min(start+BATCH,TOTAL)
    payload={"schema":"zero-mercy-cyberpunk-batch-v1","batch_index":index,"batch_size":end-start,
      "grid":{"columns":COLS,"rows":ROWS,"tile_degrees":.1,"total_tiles":TOTAL},
      "provenance":"fictional game data, not real OSM/DEM","tiles":[make_tile(i) for i in range(start,end)]}
    out.mkdir(parents=True,exist_ok=True)
    path=out/f"batch_{index:05d}.json.gz"
    with gzip.open(path,"wt",encoding="utf-8",compresslevel=6) as f: json.dump(payload,f,separators=(",",":"))
    return path

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--batch",type=int)
    p.add_argument("--start-batch",type=int,default=0)
    p.add_argument("--count",type=int,default=1)
    p.add_argument("--all",action="store_true")
    p.add_argument("--out",type=Path,default=Path("zero_mercy_tiles"))
    a=p.parse_args()
    if a.batch is not None: print(write_batch(a.batch,a.out)); return
    count=BATCHES if a.all else a.count
    if a.start_batch<0 or a.start_batch+count>BATCHES: p.error("batch range exceeds world")
    for i in range(a.start_batch,a.start_batch+count): print(write_batch(i,a.out))
    print(f"generated_batches={count} generated_tiles={sum(min(BATCH,TOTAL-i*BATCH) for i in range(a.start_batch,a.start_batch+count))}")
if __name__=="__main__": main()
