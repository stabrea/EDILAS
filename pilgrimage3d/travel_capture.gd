extends RefCounted
## Derived from measured overground walks and runs by Riglet, Delphin,
## Claquesin, Orliac, Ornetti, Laroche and Gueugnon (2024).
## CC0 1.0 • https://doi.org/10.6084/m9.figshare.25592865.v1
## 24 samples per stride, centered on each channel's mean. Distances
## are in 0.1 mm and angles in 0.1 mrad. Left support centers on 0.25.
const HIP := 0     # lateral, vertical, yaw, roll
const TORSO := 1   # lean, yaw, roll, pelvic pitch
const ARMS := 2    # shoulder and elbow flexion, right then left
const COUNT := 24
const CHANNELS := 3

const WALK : Array[Vector4] = [
	Vector4(16,-208,-907,770), Vector4(-121,498,5,-213), Vector4(-2687,-2929,2100,1971),
	Vector4(63,-156,-759,1038), Vector4(-175,535,-55,-218), Vector4(-2023,-2482,1946,1916),
	Vector4(109,-78,-611,1063), Vector4(-175,414,-93,-221), Vector4(-1503,-1745,1613,1769),
	Vector4(146,12,-498,821), Vector4(-153,202,-123,-173), Vector4(-1092,-838,1107,1564),
	Vector4(171,101,-383,438), Vector4(-128,20,-142,-73), Vector4(-603,18,485,1249),
	Vector4(178,171,-234,65), Vector4(-91,-71,-135,35), Vector4(66,640,-162,737),
	Vector4(166,201,-55,-211), Vector4(-29,-107,-108,111), Vector4(834,995,-768,9),
	Vector4(139,172,162,-359), Vector4(50,-150,-92,146), Vector4(1550,1197,-1332,-838),
	Vector4(107,87,439,-374), Vector4(115,-211,-104,153), Vector4(2131,1394,-1876,-1652),
	Vector4(77,-29,749,-315), Vector4(141,-259,-119,152), Vector4(2581,1671,-2337,-2323),
	Vector4(47,-135,973,-315), Vector4(122,-286,-98,156), Vector4(2899,2019,-2551,-2810),
	Vector4(7,-197,994,-480), Vector4(70,-318,-39,156), Vector4(3041,2356,-2384,-3095),
	Vector4(-46,-198,833,-767), Vector4(5,-359,23,134), Vector4(2961,2571,-1903,-3113),
	Vector4(-101,-145,640,-981), Vector4(-50,-356,58,83), Vector4(2656,2566,-1352,-2758),
	Vector4(-143,-57,537,-953), Vector4(-73,-258,72,37), Vector4(2152,2306,-948,-1985),
	Vector4(-163,45,494,-684), Vector4(-55,-88,88,53), Vector4(1486,1817,-692,-914),
	Vector4(-164,141,399,-324), Vector4(-12,58,104,143), Vector4(712,1153,-404,176),
	Vector4(-153,209,209,-20), Vector4(33,106,102,235), Vector4(-98,354,56,981),
	Vector4(-133,227,-11,174), Vector4(70,66,85,221), Vector4(-901,-537,644,1357),
	Vector4(-109,180,-199,260), Vector4(108,9,83,68), Vector4(-1710,-1433,1197,1405),
	Vector4(-84,77,-381,256), Vector4(141,-6,113,-144), Vector4(-2515,-2206,1598,1369),
	Vector4(-64,-50,-605,212), Vector4(142,46,148,-287), Vector4(-3182,-2749,1849,1448),
	Vector4(-46,-158,-833,242), Vector4(85,170,142,-305), Vector4(-3481,-3037,2010,1660),
	Vector4(-21,-214,-953,442), Vector4(-19,345,83,-251), Vector4(-3274,-3098,2104,1877),
]
const RUN : Array[Vector4] = [
	Vector4(-2,393,586,795), Vector4(-379,1976,-126,572), Vector4(-2245,-1936,1876,406),
	Vector4(6,286,683,501), Vector4(-402,1808,-184,292), Vector4(-1877,-1641,1747,312),
	Vector4(34,114,733,407), Vector4(-337,1583,-223,-140), Vector4(-1430,-1091,1316,292),
	Vector4(72,-70,706,543), Vector4(-182,1312,-229,-541), Vector4(-917,-419,612,360),
	Vector4(102,-212,571,709), Vector4(29,958,-201,-739), Vector4(-338,155,-209,446),
	Vector4(112,-275,359,658), Vector4(233,479,-151,-679), Vector4(293,455,-922,436),
	Vector4(102,-250,150,310), Vector4(364,-116,-98,-435), Vector4(938,482,-1354,256),
	Vector4(81,-152,-4,-211), Vector4(388,-745,-53,-122), Vector4(1546,392,-1491,-54),
	Vector4(54,-8,-117,-711), Vector4(319,-1291,-24,194), Vector4(2090,343,-1456,-373),
	Vector4(25,145,-227,-1048), Vector4(196,-1666,-5,495), Vector4(2568,374,-1387,-600),
	Vector4(0,268,-333,-1152), Vector4(56,-1849,10,750), Vector4(2972,431,-1335,-730),
	Vector4(-16,318,-406,-1029), Vector4(-70,-1871,25,873), Vector4(3249,484,-1264,-807),
	Vector4(-28,267,-447,-781), Vector4(-153,-1785,43,772), Vector4(3289,569,-1133,-841),
	Vector4(-46,120,-496,-588), Vector4(-162,-1640,70,429), Vector4(2969,736,-940,-780),
	Vector4(-73,-80,-563,-573), Vector4(-90,-1468,112,-55), Vector4(2228,976,-704,-589),
	Vector4(-98,-269,-596,-685), Vector4(32,-1270,169,-506), Vector4(1134,1206,-428,-315),
	Vector4(-105,-391,-534,-725), Vector4(145,-1004,222,-769), Vector4(-108,1323,-109,-60),
	Vector4(-91,-422,-389,-542), Vector4(200,-616,244,-788), Vector4(-1233,1232,228,110),
	Vector4(-67,-362,-241,-152), Vector4(185,-85,219,-608), Vector4(-2047,879,539,212),
	Vector4(-42,-230,-141,306), Vector4(124,537,156,-328), Vector4(-2504,281,799,307),
	Vector4(-21,-49,-59,714), Vector4(38,1147,85,-30), Vector4(-2689,-454,1031,421),
	Vector4(-5,146,69,1018), Vector4(-64,1635,27,250), Vector4(-2720,-1156,1275,522),
	Vector4(4,311,253,1160), Vector4(-179,1935,-19,487), Vector4(-2661,-1677,1539,559),
	Vector4(3,402,441,1076), Vector4(-293,2037,-68,624), Vector4(-2508,-1945,1771,510),
]

# Keep value and velocity continuous at the last-to-first sample.
static func _at(keys: Array[Vector4], channel: int, index: int, t: float) -> Vector4:
	var current := index*CHANNELS+channel
	var next := (current+CHANNELS)%keys.size()
	var before := (current+keys.size()-CHANNELS)%keys.size()
	var after := (next+CHANNELS)%keys.size()
	return keys[current].cubic_interpolate(keys[next],keys[before],keys[after],t)

static func sample(channel: int, phase: float, run: float) -> Vector4:
	var cursor := fposmod(phase,1.0)*COUNT
	var index := floori(cursor)
	var t := cursor-index
	var walk := _at(WALK,channel,index,t)
	return walk.lerp(_at(RUN,channel,index,t),run)*0.0001
