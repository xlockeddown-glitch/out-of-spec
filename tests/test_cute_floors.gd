extends RefCounted
## In the cute look no outdoor floor may lie within a centimetre of the ground or of another floor
## over it, or the two flicker. Worked out from the meshes the farm scene really shows.

## Its checks fill or swap cached models, so the runner drops them after each test.
const FRESH_MODELS_EACH_TEST := true
const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const GRID_M: float = 0.1
const CLOSE_M: float = 0.01
## Ground that climbs more than this for each metre along is a bank, not a floor. Kept under
## WestRiver.LIP_SLOPE, so the river's lip always counts as one.
const STEEP: float = 0.3
## A patch smaller than this is a voxel's edge, not a floor.
const PATCH_M2: float = 0.08
## Things that stand this high off the ground are not floors.
const FLOOR_TOP_M: float = 1.0
const WORLD_SEED: int = 1234
const HULL_M: float = 0.001
const WORLD: String = "WorldView/WorldViewport/World/"

## Every solid thing in the farm, written down from the finished farm before the plain look went. All
## numbers are the world's, in meters. One thing to a row, in tree order, and its shapes after it:
##   path  kind+layer,mask  x y z  turn | shape name  x y z  turn  form  size... [off]
## S is a StaticBody3D, A an Area3D, C a CharacterBody3D. @ is a shape Godot named itself. y90 is a turn
## of 90 degrees about y; none on a body is no turn, none on a shape is its body's. Off is disabled.
## A row that starts with a tab goes on with the one before. DEEP stands for the DEEP_WATER rows.
const SOLIDS: String = """
Ground S5,0 0 0 0 | @ 0 0 0 Heights 240 7.398438 240
Rocks/RockA S5,0 -17 0 -10 | Shape -17 2 -10 Box 5 4 4
Rocks/RockB S5,0 -27 0 -10 | Shape -27 1.75 -10 Box 4 3.5 5
Rocks/RockC S5,0 27 0 3 | Shape 27 2 3 Box 4 4 4
Rocks/RockD S5,0 -9 0 27 | Shape -9 1.5 27 Box 3 3 3
Airlock A8,0 25.1 0 14 y45 | Shape 25.1 1.95 14 Box 3.9 3.9 1.4
Airlock/Lab/Body S5,0 19.768415 0 8.668415 y-135 | Dome 19.768415 3.9 8.668415 Can 6.35 7.8 | Vestibule 24.364619 1.95 13.080776 Box 4.42 3.9 2.34
Airlock/Lab/ChillerModel/Inspect A8,0 26.931407 0.8 9.665436 y-98 | Shape 26.931407 0.8 9.665436 Box 2 1.6 1.6
FieldCalPad A0,2 13.5 0 15 | Shape 13.5 1.5 15 Box 4 3 4
FieldCalPad/Tripod/Inspect A8,0 16 0.7 14.2 | Shape 16 0.7 14.2 Box 0.7 1.4 0.7
FieldCalPad/EncoderJig/Inspect A8,0 10.9 0.2 15 y-180 | Shape 10.9 0.2 15 Box 0.6 0.4 0.6
FieldCalPad/RotaryTable/Inspect A8,0 10.9 0.15 16 y-180 | Shape 10.9 0.15 16 Box 0.6 0.3 0.6
FieldCalPad/SignModel/Inspect A8,0 10.9 0.9 12.4 y-135 | Shape 10.9 0.9 12.4 Box 1.6 1.8 0.6
TunnelMouth S1,0 20.5 0 -19 | SideW 17.9 1.5 -19 Box 1.8 3 2.4 | SideE 23.1 1.5 -19 Box 1.8 3 2.4 | Back 20.5 1.5 -19.8 Box 4 3 0.8
TunnelPad A0,2 20.5 0 -15.5 | Shape 20.5 1.5 -15.5 Box 4 3 4
BramFuelStand S5,0 19.7 0 -5.1 | Shape 19.7 0.8 -5.1 Box 1.4 1.6 0.8
BramBay A0,2 16 0 -2 | Shape 16 1.5 -2 Box 5 3 5
BramBay/Visual/Frame S5,0 16 0 -2 y90
	| Wall 13.6 1.3 -2 Box 4 2.6 0.2
	| BackL 13.8 1.3 0.1 Box 0.6 2.6 0.6
	| BackR 13.8 1.3 -4.1 Box 0.6 2.6 0.6
	| MiddleL 15.4 1.3 0.3 Box 0.2 2.6 0.2
	| MiddleR 15.4 1.3 -4.3 Box 0.2 2.6 0.2
	| FrontL 17.2 1.3 0.1 Box 0.6 2.6 0.6
	| FrontR 17.2 1.3 -4.1 Box 0.6 2.6 0.6
BramBay/JobBoard S5,0 17.5 0 2.4 y25 | Shape 17.5 0.9 2.4 Box 1.94 1.8 0.3
BramBay/LinBasket S5,0 17 0 -5.3 | Shape 17 0.33 -5.3 Can 0.56 0.66
Rover C2,1 0 0.05 2 | CollisionShape3D 0 0.55 2 Box 1.6 1 2.4
IrrigationJunctionModel/Inspect A8,0 -9 0.4 13.2 y-180 | Shape -9 0.4 13.2 Box 1.2 0.8 1.2
SoilProbeModel/Inspect A8,0 -7.8 0.3 12.5 y-180 | Shape -7.8 0.3 12.5 Box 0.3 0.6 0.3
HangingFieldScalePost/Inspect A8,0 -20.32 0.675 9.2 | Shape -20.32 0.675 9.2 Box 0.7 1.35 0.6
RoverPadModel/Inspect A8,0 16.2 -0.03 -2 y-90 | Shape 16.2 -0.03 -2 Box 2.2 0.3 2.6
AirDryerModel/Inspect A8,0 14.5 0.7 -5.1 y-180 | Shape 14.5 0.7 -5.1 Box 1 1.4 0.8
WaterCisternModel/Inspect A8,0 -11.6 0.9 13.2 y90 | Shape -11.6 0.9 13.2 Box 1.6 1.8 1.6
WeatherMastModel/Inspect A8,0 5.5 0.9 16.5 y-180 | Shape 5.5 0.9 16.5 Box 1 1.8 1
SolarSkidModel/Inspect A8,0 -9.5 0.6 17 y-180 | Shape -9.5 0.6 17 Box 1.6 1.2 1.2
CoreDrillModel/Inspect A8,0 -17.5 0.8 5.4 y-180 | Shape -17.5 0.8 5.4 Box 1.2 1.6 1.2
SortingSkipModel/Inspect A8,0 -14 0.5 1 y-180 | Shape -14 0.5 1 Box 1.4 1 1.2
ThumperModel/Inspect A8,0 -17 0.5 -4.6 y-180 | Shape -17 0.5 -4.6 Box 0.8 1 0.8
HarvestCrateModel/Inspect A8,0 3 0.3 13 y-180 | Shape 3 0.3 13 Box 1 0.6 0.8
ShippingPalletModel/Inspect A8,0 1 0.15 13.3 y-180 | Shape 1 0.15 13.3 Box 1.4 0.3 1.2
Gulch/CulvertBridge/Inspect A8,0 1 0.2 -25 | Shape 1 0.2 -25 Box 2 1.2 2
HillDressing/@StaticBody3D@ S5,0 63 3.058154 3 | @ 63 4.558154 3 Box 3.5 3 2.5
HillDressing/@StaticBody3D@ S5,0 47 3.371875 61 | @ 47 4.771875 61 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 49 3.371875 61 | @ 49 4.071875 61 Box 2 1.4 2
HillDressing/@StaticBody3D@ S5,0 51 3.385938 61 | @ 51 4.285938 61 Box 2 1.8 1.2
HillDressing/@StaticBody3D@ S5,0 63 3.414844 47 | @ 63 4.414844 47 Box 2 2 2
HillDressing/@StaticBody3D@ S5,0 63 3.364063 49 | @ 63 4.064063 49 Box 2 1.4 2
HillDressing/@StaticBody3D@ S5,0 45 3.852344 -33 | @ 45 4.852344 -33 Box 2 2 2
HillDressing/@StaticBody3D@ S5,0 47 3.922656 -33 | @ 47 4.622656 -33 Box 2 1.4 2
HillDressing/@StaticBody3D@ S5,0 49 3.942969 -33 | @ 49 4.842969 -33 Box 2 1.8 1.2
HillDressing/@StaticBody3D@ S5,0 -31 3.239063 47 | @ -31 4.639062 47 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 -31 3.180469 49 | @ -31 3.880469 49 Box 2 1.4 2
HillDressing/@StaticBody3D@ S5,0 -31 3.15625 51 | @ -31 4.05625 51 Box 1.2 1.8 2
HillDressing/@StaticBody3D@ S5,0 77 1.814063 45 | @ 77 2.714063 45 Box 1.2 1.8 2
HillDressing/@StaticBody3D@ S5,0 77 1.79375 47 | @ 77 2.49375 47 Box 2 1.4 2
HillDressing/@StaticBody3D@ S5,0 77 1.778125 49 | @ 77 2.778125 49 Box 2 2 2
HillDressing/@StaticBody3D@ S5,0 51 5.325 43 | @ 51 6.725 43 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 45 5.422656 -49 | @ 45 6.822656 -49 Box 2.4 2.8 2.4
HillDressing/@StaticBody3D@ S5,0 -47 5.6375 45 | @ -47 7.0375 45 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 39 4.500781 47 | @ 39 5.900781 47 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 57 4.264531 51 | @ 57 5.664531 51 Box 2.4 2.8 2.4
HillDressing/@StaticBody3D@ S5,0 55 4.703906 -43 | @ 55 6.103906 -43 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 -37 4.633594 47 | @ -37 6.033594 47 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 5 2.585469 61 | @ 5 3.985469 61 Box 2.4 2.8 2.4
HillDressing/@StaticBody3D@ S5,0 -69 1.871875 19 | @ -69 3.271875 19 Box 2 2.8 2
HillDressing/@StaticBody3D@ S5,0 11 2.783281 -61 | @ 11 4.183281 -61 Box 2.4 2.8 2.4
HillDressing/@StaticBody3D@ S5,0 57 4.489062 45 | @ 57 5.489062 45 Box 2 2 2
HillDressing/@StaticBody3D@ S5,0 43 4.270312 -55 | @ 43 5.270312 -55 Box 2 2 2
HillDressing/@StaticBody3D@ S5,0 -53 4.289844 51 | @ -53 5.289844 51 Box 2 2 2
WestRiver/RodBench/Solid S1,0 -37 1.375555 18.6 | @ -37 0.945555 18.6 Box 1.6 0.98 0.8
WestRiver/BridgeWall S1,0 -43.03668 -1.85 12.08369 y-140.9061 | @ -39.83521 -0.34375 9.482498 Box 2.75 3.0125 0.5
	| @ -41.96952 -0.23125 11.21663 Box 2.75 3.2375 0.5 | @ -44.10384 -0.11875 12.95076 Box 2.75 3.4625 0.5
	| @ -46.23815 -0.00625 14.68489 Box 2.75 3.6875 0.5
WestRiver/BridgeWall2 S1,0 -48.90119 -1.85 4.865832 y-140.9061 | @ -45.69972 -0.34375 2.264637 Box 2.75 3.0125 0.5
	| @ -47.83403 -0.23125 3.998767 Box 2.75 3.2375 0.5 | @ -49.96835 -0.11875 5.732897 Box 2.75 3.4625 0.5
	| @ -52.10266 -0.00625 7.467027 Box 2.75 3.6875 0.5
DEEP
Ford/Deep S1,0 63 2.7 7.55 | @ 63 2.7 7.55 Box 5 4 0.5
Ford/Deep2 S1,0 63 2.7 8.05 | @ 63 2.7 8.05 Box 6 4 0.5
Ford/Deep3 S1,0 63 2.7 8.55 | @ 63 2.7 8.55 Box 6 4 0.5
SinkholePad A0,2 -30 0 -46 | @ -30 1.5 -46 Box 4 3 4
MineGatePad A0,2 12 0 -32.5 | @ 12 1.5 -32.5 Box 5 3 3
ColonyRuinEntrance/OutcropBody S1,0 94 1.167969 10 | @ 95.5 2.467969 10 Box 5 2.6 7 | @ 96.4 2.867969 7.4 Box 2.2 3.4 2.4
	| @ 94.6 2.067969 13 Box 2 1.8 2.6 | @ 92.6 1.667969 6.6 Box 1.4 1 1.4
CrockeryTray S0,0 83 1.476563 15 y45 | @ 82.752513 2.676563 14.752513 Box 1.76 2.4 0.36 | @ 83.282843 1.726563 15.282843 Box 1.2 0.5 0.68
ColonyRuinPad A0,2 88 1.402344 10 | @ 88 2.902344 10 Box 5 3 5
MaybeShedEntrance/@StaticBody3D@ S1,0 -63 0.238281 -43 y-90 | @ -63 1.838281 -43 Box 6.2 3.2 4.6
MaybeShedPad A0,2 -56 0.0625 -43 | @ -56 1.5625 -43 Box 5 3 5
MaybeShedPad/YardGate/Solid S1,0 -51.4 0 -48.8 | @ -51.4 0.8 -48.8 Box 2.4 1.6 0.3
ClaimPatch/RozRover/Solid S1,0 -93 1.21875 81 | @ -92 2.31875 80 Box 3.2 2.2 3.8
ClaimPatch/ClaimBoard/Solid S1,0 -89 1.363281 73 y-135 | @ -89 2.563281 73 Box 2.6 2.4 0.8
ClaimPatch/PatchSign/Solid S1,0 -97 1.132813 76 y-135 | @ -97 3.232812 76 Box 1.6 4.2 0.6
ClaimPatch/CheckPost/Solid S1,0 -99.58846 0.929447 64 y60 | @ -99.58846 2.229447 64 Box 0.6 2.6 0.6
RiverPumpSite/PipeWestDive/Solid S1,0 -40.5 0 12 y180 | @ -40.5 0.3 12 Box 1 0.6 0.6
RiverPumpSite/PumpHouse/Solid S1,0 -38 0 11.3 y180 | @ -38 1.4 11 Box 3.7 2.8 2.3
RiverPumpSite/GaugeBefore/Solid S1,0 -39.4 0 12.45 y180 | @ -39.4 0.75 12.45 Box 0.8 1.5 0.5
RiverPumpSite/GaugeAfter/Solid S1,0 -36.6 0 12.45 y180 | @ -36.6 0.75 12.45 Box 0.8 1.5 0.5
RiverPumpSite/PipeMid/Solid S1,0 -35 0 12 | @ -35 0.3 12 Box 2 0.6 0.6
RiverPumpSite/PipeGapWestDive/Solid S1,0 -33.5 0 12 | @ -33.5 0.3 12 Box 1 0.6 0.6
RiverPumpSite/PipeGapEastDive/Solid S1,0 -29.5 0 12 y180 | @ -29.5 0.3 12 Box 1 0.6 0.6
RiverPumpSite/FlowMeter/Solid S1,0 -28.5 0 12 y180 | @ -28.5 0.6 12 Box 1 1.2 0.7
RiverPumpSite/PipeEast/Solid S1,0 -27 0 12 | @ -27 0.3 12 Box 2 0.6 0.6
RiverPumpSite/WeighTank/Solid S1,0 -26.4 0 14.4 y180 | @ -26.4 1.05 14.4 Box 1.8 2.1 1.8
RiverPumpSite/Outfall/Solid S1,0 -25.2 0 12 | @ -25.2 0.65 12 Box 1.6 1.3 1.4
RiverPumpSite/WaterPlant/PlantFeedDive/Solid S1,0 -31.4 0 9.45 y180 | @ -31.4 0.3 9.45 Box 1 0.6 0.6
RiverPumpSite/WaterPlant/PlantFilter/Solid S1,0 -30.4 0 9.3 | @ -30.4 0.95 9.3 Box 1 1.9 0.87
RiverPumpSite/WaterPlant/PlantCleanPipe0/Solid S1,0 -28.9 0 9.3 | @ -28.9 0.3 9.3 Box 2 0.6 0.6
RiverPumpSite/WaterPlant/PlantCleanPipe1/Solid S1,0 -26.9 0 9.3 | @ -26.9 0.3 9.3 Box 2 0.6 0.6
RiverPumpSite/WaterPlant/PlantPanel/Solid S1,0 -27 0 7.55 | @ -27 0.95 7.55 Box 1.1 1.9 0.55
RiverPumpSite/WaterPlant/PlantCleanTank/Solid S1,0 -24.95 0 8.6 y-90 | @ -24.95 1.15 8.6 Box 1.85 2.3 1.9
RiverPumpSite/WaterPlant/PlantWasteDrum/Solid S1,0 -31.55 0 8 | @ -31.55 0.5 8 Box 0.7 1 0.7
BottlePost/Jetty S1,0 -43 -0.4 24.4 y45 | @ -43 1.4 24.4 Box 2.5 3.6 0.5
@Node3D@/PuckerBeach/LifeguardChair/Solid S1,0 92.5 1 -81.3 y-180 | @ 92.5 2.8 -81.3 Box 1.7 3.6 2
@Node3D@/PuckerBeach/LifeguardHut/Solid S1,0 90.4 1 -81.3 y-180 | @ 90.4 2 -81.3 Box 1.7 2 1.6
@Node3D@/PuckerBeach/TowelRack/Solid S1,0 94.7 1 -81 y-180 | @ 94.7 2 -81 Box 1.6 2 0.7
@Node3D@/PuckerBeach/BeachSign/Solid S1,0 89.4 1.11414 -79.3 y-180 | @ 89.4 2.11414 -79.3 Box 1.4 2 0.4
@Node3D@/PuckerBeach/NorthDrainSolids/Solid S1,0 69.8 1.45 -95.2 y-180 | @ 70.654 2.85 -95.36449 Box 3.948 2.8 1.029
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 67.287 2.85 -95.36449 Box 0.63 2.8 1.029
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 68.14101 2.85 -95.3855 Box 1.078 2.8 0.749
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 71.788 2.85 -94.598 Box 0.672 2.8 0.504
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 71.788 2.85 -94.2935 Box 0.84 2.8 0.105
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 70.64 2.85 -94.542 Box 0.672 2.8 0.616
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 70.64 2.85 -94.1815 Box 0.84 2.8 0.105
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 69.492 2.85 -94.584 Box 0.672 2.8 0.532
@Node3D@/PuckerBeach/NorthDrainSolids/@StaticBody3D@ S1,0 69.8 1.45 -95.2 y-180 | @ 69.492 2.85 -94.2655 Box 0.84 2.8 0.105
@Node3D@/PuckerBeach/NorthDrainSolids/@Node3D@/Solid S1,0 67.609 1.45 -94.80099 y-180 | @ 68.127 2.85 -94.794 Box 1.12 2.8 0.084
@Node3D@/PuckerBeach/NorthDrainSolids/@Node3D@/@StaticBody3D@ S1,0 67.609 1.45 -94.80099 y-180 | @ 68.386 2.85 -94.703 Box 0.546 2.8 0.098
@Node3D@/PuckerBeach/OdileClick A8,0 92.5 1 -81.3 | @ 92.5 2.95 -81.3 Box 1.9 3.9 2.2
@Node3D@/PuckerDeep S1,0 92 2 -99.25 | @ 92 2 -99.25 Box 3.550235 4 0.5
@Node3D@/PuckerDeep2 S1,0 92 2 -98.75 | @ 92 2 -98.75 Box 7.97816 4 0.5
@Node3D@/PuckerDeep3 S1,0 92 2 -98.25 | @ 92 2 -98.25 Box 10.5317 4 0.5
@Node3D@/PuckerDeep4 S1,0 92 2 -97.75 | @ 92 2 -97.75 Box 12.42582 4 0.5
@Node3D@/PuckerDeep5 S1,0 92 2 -97.25 | @ 92 2 -97.25 Box 13.93213 4 0.5
@Node3D@/PuckerDeep6 S1,0 92 2 -96.75 | @ 92 2 -96.75 Box 15.16661 4 0.5
@Node3D@/PuckerDeep7 S1,0 92 2 -96.25 | @ 92 2 -96.25 Box 16.19156 4 0.5
@Node3D@/PuckerDeep8 S1,0 92 2 -95.75 | @ 92 2 -95.75 Box 17.04482 4 0.5
@Node3D@/PuckerDeep9 S1,0 92 2 -95.25 | @ 92 2 -95.25 Box 17.75117 4 0.5
@Node3D@/PuckerDeep10 S1,0 92 2 -94.75 | @ 92 2 -94.75 Box 18.3276 4 0.5
@Node3D@/PuckerDeep11 S1,0 92 2 -94.25 | @ 92 2 -94.25 Box 18.78608 4 0.5
@Node3D@/PuckerDeep12 S1,0 92 2 -93.75 | @ 92 2 -93.75 Box 19.13507 4 0.5
@Node3D@/PuckerDeep13 S1,0 92 2 -93.25 | @ 92 2 -93.25 Box 19.38051 4 0.5
@Node3D@/PuckerDeep14 S1,0 92 2 -92.75 | @ 92 2 -92.75 Box 19.52629 4 0.5
@Node3D@/PuckerDeep15 S1,0 92 2 -92.25 | @ 92 2 -92.25 Box 19.57464 4 0.5
@Node3D@/PuckerDeep16 S1,0 92 2 -91.75 | @ 92 2 -91.75 Box 19.57464 4 0.5
@Node3D@/PuckerDeep17 S1,0 92 2 -91.25 | @ 92 2 -91.25 Box 19.52629 4 0.5
@Node3D@/PuckerDeep18 S1,0 92 2 -90.75 | @ 92 2 -90.75 Box 19.38051 4 0.5
@Node3D@/PuckerDeep19 S1,0 92 2 -90.25 | @ 92 2 -90.25 Box 19.13507 4 0.5
@Node3D@/PuckerDeep20 S1,0 92 2 -89.75 | @ 92 2 -89.75 Box 18.78608 4 0.5
@Node3D@/PuckerDeep21 S1,0 92 2 -89.25 | @ 92 2 -89.25 Box 18.3276 4 0.5
@Node3D@/PuckerDeep22 S1,0 92 2 -88.75 | @ 92 2 -88.75 Box 17.75117 4 0.5
@Node3D@/PuckerDeep23 S1,0 92 2 -88.25 | @ 92 2 -88.25 Box 17.04482 4 0.5
@Node3D@/PuckerDeep24 S1,0 92 2 -87.75 | @ 92 2 -87.75 Box 16.19156 4 0.5
@Node3D@/PuckerDeep25 S1,0 92 2 -87.25 | @ 92 2 -87.25 Box 15.16661 4 0.5
@Node3D@/PuckerDeep26 S1,0 92 2 -86.75 | @ 92 2 -86.75 Box 13.93213 4 0.5
@Node3D@/PuckerDeep27 S1,0 92 2 -86.25 | @ 92 2 -86.25 Box 12.42582 4 0.5
@Node3D@/PuckerDeep28 S1,0 92 2 -85.75 | @ 92 2 -85.75 Box 10.5317 4 0.5
@Node3D@/PuckerDeep29 S1,0 92 2 -85.25 | @ 92 2 -85.25 Box 7.97816 4 0.5
@Node3D@/PuckerDeep30 S1,0 92 2 -84.75 | @ 92 2 -84.75 Box 3.550235 4 0.5
CupboardCrack/Solid S0,1 -100 0.5 -9 | @ -100 0.5 -9 Hull 4.694446 1.145284 0.859929 | @ -100 0.5 -9 Hull 4.694446 1.148149 1.664778
	| @ -100 0.5 -9 Hull 3.866701 1.127099 2.393294 | @ -100 0.5 -9 Hull 3.185406 1.11128 2.849044 | @ -100 0.5 -9 Hull 2.344776 1.090993 2.941978
	| @ -100 0.5 -9 Hull 1.423966 1.06789 3.073351 | @ -100 0.5 -9 Hull 0.740885 1.04929 3.073351 | @ -100 0.5 -9 Hull 0.85098 1.033707 3.164269
	| @ -100 0.5 -9 Hull 1.737551 1.037557 3.17641 | @ -100 0.5 -9 Hull 2.838556 1.042336 3.192828 | @ -100 0.5 -9 Hull 3.462443 1.044935 3.11885
	| @ -100 0.5 -9 Hull 3.736968 1.046229 2.341341 | @ -100 0.5 -9 Hull 4.026132 1.047381 1.39275 | @ -100 0.5 -9 Hull 4.026132 1.047381 0.930803
	| @ -100 0.5 -9 Hull 3.996485 1.047252 1.489472 | @ -100 0.5 -9 Hull 3.996485 1.047252 2.344455 | @ -100 0.5 -9 Hull 3.467046 1.045062 2.692664
	| @ -100 0.5 -9 Hull 2.45067 1.040649 3.034568 | @ -100 0.5 -9 Hull 1.659963 1.037218 3.167921 | @ -100 0.5 -9 Hull 0.851962 1.03371 3.416955
	| @ -100 0.5 -9 Hull 0.836552 1.051811 3.484217 | @ -100 0.5 -9 Hull 1.580507 1.072025 3.47555 | @ -100 0.5 -9 Hull 2.140832 1.084612 3.265401
	| @ -100 0.5 -9 Hull 2.783324 1.100479 2.60124 | @ -100 0.5 -9 Hull 3.685068 1.123732 2.091197 | @ -100 0.5 -9 Hull 4.078098 1.131143 1.58572
	| @ -100 0.5 -9 Hull 4.520671 1.142339 0.76045 | @ -100 0.5 -9 Hull 4.451228 0.944026 0.799057 | @ -100 0.5 -9 Hull 4.273817 0.933386 1.545374
	| @ -100 0.5 -9 Hull 3.609278 0.89505 2.098911 | @ -100 0.5 -9 Hull 2.808334 0.849011 2.611683 | @ -100 0.5 -9 Hull 2.159458 0.811886 2.926969
	| @ -100 0.5 -9 Hull 1.424096 0.769507 2.934193 | @ -100 0.5 -9 Hull 0.712252 0.726706 3.097892 | @ -100 0.5 -9 Hull 0.75698 0.710363 3.097892
	| @ -100 0.5 -9 Hull 1.572046 0.734448 2.881253 | @ -100 0.5 -9 Hull 2.581688 0.764233 2.969021 | @ -100 0.5 -9 Hull 3.181815 0.781935 2.841422
	| @ -100 0.5 -9 Hull 3.811028 0.800502 2.154368 | @ -100 0.5 -9 Hull 3.910774 0.803437 1.421919 | @ -100 0.5 -9 Hull 3.821142 0.800789 0.900834
	| @ -100 0.5 -9 Hull 3.710788 0.797532 1.335328 | @ -100 0.5 -9 Hull 3.578598 0.793647 2.081549 | @ -100 0.5 -9 Hull 3.073967 0.77876 2.52892
	| @ -100 0.5 -9 Hull 2.297752 0.755853 2.807507 | @ -100 0.5 -9 Hull 1.531808 0.733232 3.254431 | @ -100 0.5 -9 Hull 0.870612 0.713728 3.294203
	| @ -100 0.5 -9 Hull 0.792747 0.731198 3.288632 | @ -100 0.5 -9 Hull 1.433901 0.770235 3.288632 | @ -100 0.5 -9 Hull 1.857168 0.794511 2.947409
	| @ -100 0.5 -9 Hull 2.714143 0.843573 2.246089 | @ -100 0.5 -9 Hull 3.464054 0.886867 2.028514 | @ -100 0.5 -9 Hull 4.163028 0.926906 1.472621
	| @ -100 0.5 -9 Hull 4.451228 0.944026 0.800822 | @ -100 0.5 -9 Hull 3.75265 1.019778 0.708284 | @ -100 0.5 -9 Hull 3.75265 1.01958 1.346292
	| @ -100 0.5 -9 Hull 3.15806 0.967645 1.910997 | @ -100 0.5 -9 Hull 2.540625 0.914887 2.572683 | @ -100 0.5 -9 Hull 2.115222 0.877913 2.665373
	| @ -100 0.5 -9 Hull 1.277811 0.805648 2.734658 | @ -100 0.5 -9 Hull 0.656077 0.750396 2.738157 | @ -100 0.5 -9 Hull 0.655566 0.734665 2.611663
	| @ -100 0.5 -9 Hull 1.440621 0.781114 2.632146 | @ -100 0.5 -9 Hull 2.345687 0.83454 2.650449 | @ -100 0.5 -9 Hull 3.137221 0.881233 2.576383
	| @ -100 0.5 -9 Hull 3.403811 0.896938 2.120835 | @ -100 0.5 -9 Hull 3.442155 0.899198 1.268286 | @ -100 0.5 -9 Hull 3.442155 0.899198 0.789009
	| @ -100 0.5 -9 Hull 3.163624 0.882755 1.139568 | @ -100 0.5 -9 Hull 3.08597 0.878169 1.966318 | @ -100 0.5 -9 Hull 2.908653 0.867738 2.305164
	| @ -100 0.5 -9 Hull 2.098754 0.81994 2.74645 | @ -100 0.5 -9 Hull 1.503182 0.784768 2.905563 | @ -100 0.5 -9 Hull 0.779105 0.742055 2.893746
	| @ -100 0.5 -9 Hull 0.693923 0.753586 2.886026 | @ -100 0.5 -9 Hull 1.224503 0.801216 2.885993 | @ -100 0.5 -9 Hull 1.811541 0.851757 2.532453
	| @ -100 0.5 -9 Hull 2.489654 0.910138 2.203323 | @ -100 0.5 -9 Hull 3.294107 0.979498 1.872657 | @ -100 0.5 -9 Hull 3.697428 1.014884 1.431982
	| @ -100 0.5 -9 Hull 3.732596 1.018005 0.707656 | @ -100 0.5 -9 Hull 3.215783 1.074121 1.840549 | @ -100 0.5 -9 Hull 2.304971 0.968513 2.184537
	| @ -100 0.5 -9 Hull 1.681769 0.864734 2.229389 | @ -100 0.5 -9 Hull 2.733425 0.946033 2.313739 | @ -100 0.5 -9 Hull 2.837392 0.955227 2.053036
	| @ -100 0.5 -9 Hull 2.781645 0.950304 2.201083 | @ -100 0.5 -9 Hull 1.714199 0.868815 2.366204 | @ -100 0.5 -9 Hull 2.081085 0.942532 2.380023
	| @ -100 0.5 -9 Hull 3.150997 1.066409 1.656671 | @ -100 0.5 -9 Hull 2.314312 1.044635 1.191434 | @ -100 0.5 -9 Hull 1.498827 0.926808 1.51874
	| @ -100 0.5 -9 Hull 1.207967 0.862353 1.63021 | @ -100 0.5 -9 Hull 1.949666 0.942123 1.629322 | @ -100 0.5 -9 Hull 1.994712 0.947337 1.442384
	| @ -100 0.5 -9 Hull 1.942365 0.941261 1.442859 | @ -100 0.5 -9 Hull 1.175767 0.859854 1.790303 | @ -100 0.5 -9 Hull 1.405613 0.913422 1.790303
	| @ -100 0.5 -9 Hull 2.306725 1.04361 1.149832 | @ -98.55 1.9 -9 Box 2.6 3 1
SnowBank/@StaticBody3D@ S0,1 28 -0.148438 -106 | @ 28 -0.148438 -106 Faces 6.1514 3.1949 5.1471
CircusTankFront/@StaticBody3D@ S0,1 45 0.144531 105 | @ 45 2.744531 105 Can 4.6 6
GroundfallCamp/Called/LaundryPod/Solid S0,0 -86.3 1.366133 -6.1 y-135 | @ -86.3 2.816133 -6.1 Box 2.5 2.9 2.5
GroundfallCamp/Called/Shelter/Solid S0,0 -81.4 1.491406 -6.6 y-135 | @ -81.4 2.541406 -6.6 Box 2.8 2.1 1.6
GroundfallCamp/Camp/GeraldsPlanter/Solid S0,0 -81.6 1.489063 -0.8 y-135 | @ -81.6 1.789063 -0.8 Box 1.8 0.6 0.9
GroundfallCamp/VoteTable/CampTable/Solid S0,0 -84 1.453125 -14 y-135 | @ -84 1.853125 -14 Box 1.9 0.8 1.62
GroundfallCamp/Hut1/Hut/Solid S0,0 -88 1.351563 -20 y-135 | @ -88 2.351563 -20 Box 2.2 2 2.3
GroundfallCamp/Hut2/Hut/Solid S0,0 -83.6 1.467188 -20.1 y-135 | @ -83.6 2.467187 -20.1 Box 2.2 2 2.3
GroundfallCamp/Hut3/Hut/Solid S0,0 -79.9 1.498438 -17.2 y-135 | @ -79.9 2.498437 -17.2 Box 2.2 2 2.3
GroundfallCamp/Hut4/Hut/Solid S0,0 -88.1 1.322266 -15.6 y-135 | @ -88.1 2.322266 -15.6 Box 2.2 2 2.3
GroundfallCamp/Hut5/Hut/Solid S0,0 -79.9 1.498047 -12.4 y-135 | @ -79.9 2.498047 -12.4 Box 2.2 2 2.3
GroundfallCamp/EveryoneDown/LongTable1/Solid S0,0 -85.4 1.410781 -12.6 y-135 | @ -85.4 1.810781 -12.6 Box 1.9 0.8 1.62
GroundfallCamp/EveryoneDown/LongTable2/Solid S0,0 -82.6 1.478906 -15.4 y-135 | @ -82.6 1.878906 -15.4 Box 1.9 0.8 1.62
GroundfallCamp/Barometer/CampBarometer/Solid S0,0 -89.5 1.244141 -13 y-135 | @ -89.5 1.994141 -13 Box 0.64 1.5 0.64
BShiftHatch/Called/Outcrop/Solid S0,0 82.3 1.478516 -29.7 y-135 | @ 82.3 2.328516 -29.7 Box 3.2 1.7 1.6
BShiftHatch/Called/KnockingPipe/Solid S0,0 86 1.355469 -29.2 y-135 | @ 86 2.005469 -29.2 Box 0.9 1.3 0.6
SticksBridge/Called/WarmHut/Solid S0,0 84.7 1.441016 -38.5 | @ 84.7 2.491016 -38.5 Box 2.4 2.1 1.6
SticksBridge/Called/LongTable/Solid S0,0 85 1.404688 -34.6 | @ 85 1.804688 -34.6 Box 1.6 0.8 0.8
SticksBridge/Misfit/BeamSite/Solid S0,0 81 1.585938 -49 | @ 81 2.014844 -49 Box 0.6 1.5 24.8
SticksBridge/Bridge/Deck/Solid S0,0 81 2.085938 -49 | @ 81 0.775391 -49 Box 4 2.621094 24 | RampShape 81 1.264784 -62.91914 x-9.3062 Box 4 1 4.053349
	| @ 81 1.257282 -35.08273 x9.524 Box 4 1 4.055905
SticksBridge/Bridge/Post/Solid S0,0 79.2 1.479629 -64.7 | @ 79.2 1.929629 -64.7 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 80.4 1.479629 -64.7 | @ 80.4 1.929629 -64.7 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 81.6 1.479629 -64.7 | @ 81.6 1.929629 -64.7 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 82.8 1.479629 -64.7 | @ 82.8 1.929629 -64.7 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 79.2 1.465176 -33.3 | @ 79.2 1.915176 -33.3 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 80.4 1.465176 -33.3 | @ 80.4 1.915176 -33.3 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 81.6 1.465176 -33.3 | @ 81.6 1.915176 -33.3 Box 0.2 0.9 0.2
SticksBridge/Bridge/@Node3D@/Solid S0,0 82.8 1.465176 -33.3 | @ 82.8 1.915176 -33.3 Box 0.2 0.9 0.2
SticksBridge/BarHouse/BarHouse/Solid S0,0 79.75 2.085938 -49 | @ 79.75 3.185937 -49 Box 1.2 2.2 2.4
SticksBridge/BarHouse/Bench/Solid S0,0 79.65 2.085938 -46.6 y-90 | @ 79.65 2.335938 -46.6 Box 1.8 0.5 0.8
QuietHouseDoor/Invited/House/Solid S0,0 -33.2 0.953906 -97.2 y-135 | @ -33.2 2.253906 -97.2 Box 5.2 2.6 2.6
BurrowEndDoor/House/Solid S0,0 90 1.332031 72 y90 | @ 90 2.932031 72 Box 10 3.2 16
UmbraCamp/Desk/Solid S0,0 -94 -0.011719 -70 | @ -94 0.863281 -70.125 Box 1.6 1.75 1 off
UmbraCamp/PonchoLine/Solid S0,0 -94 -0.039063 -74 | @ -98 0.701563 -74 Box 0.2 1.7 0.2 off
UmbraCamp/PonchoLine/@StaticBody3D@ S0,0 -94 -0.039063 -74 | @ -90 0.853906 -74 Box 0.2 1.7 0.2 off
UmbraCamp/Tent1/Solid S0,0 -100 -0.101563 -69 | @ -100 0.548437 -69 Box 2.2 1.3 2 off
UmbraCamp/Tent2/Solid S0,0 -99 0.015625 -65 | @ -99 0.665625 -65 Box 2.2 1.3 2 off
UmbraCamp/Tent3/Solid S0,0 -94 0.066406 -64 | @ -94 0.716406 -64 Box 2 1.3 2.2 off
UmbraCamp/MeterRack/Solid S0,0 -91 0.011719 -69 | @ -91 0.736719 -69 Box 1 1.45 0.4 off
UmbraCamp/SocietyRover/Solid S0,0 -88 0.003906 -72 | @ -88 0.728906 -72 Box 1.75 1.45 2.4 off
QuillShip/Landed/Ship/Solid S0,0 40 1.476563 -83 y-135 | @ 40 3.276562 -83 Box 4.4 3.6 4
QuillShip/Landed/Ondine/Solid S0,0 36.9 1.492188 -79.5 y-135 | @ 36.9 2.592187 -79.5 Box 0.56 2.2 0.49
QuillShip/Landed/Pim/Solid S0,0 43.4 1.492891 -79.3 y-135 | @ 43.4 2.167891 -79.3 Box 0.49 1.35 0.49
QuillShip/Landed/Ballast/Solid S0,0 40.5 1.484375 -79 y-135 | @ 40.5 2.084375 -79 Box 0.77 1.2 0.77
QuillShip/Landed/Breakfast/Solid S0,0 38.7 1.480742 -78.9 y180 | @ 38.7 1.790742 -78.9 Box 2.2 0.62 0.9
NanaHome/Nana/Solid S0,0 34.4 1.488281 -82 y-135 | @ 34.4 2.188281 -82 Box 0.7 1.4 0.7
WonkyColony/Rover A8,0 -14 1.074219 92 y-135 | @ -14 1.574219 92 Box 1.92 1 1.92
WonkyColony/Scale A8,0 3.5 0.011719 37 y-135 | @ 3.5 0.811719 37 Box 0.8 1.6 0.6
WonkyColony/Door A8,0 1 -0.130859 -40.5 y-135 | @ 1 0.989141 -40.5 Box 1.96 2.24 1.68
WonkyColony/WalkIn A8,0 28.6 0 12.4 | @ 28.6 0.95 12.4 Box 1.4 1.9 1.2
WonkyColony/OnBehalf/Dot A8,0 0 0 0 | @ 0 0.95 0 Box 1.4 1.9 1.2
HonestyTin A8,0 10.75 0 -8 y-135 | @ 10.75 0.375 -8 Box 0.5 0.75 0.5
IceRampPad A0,2 -12 0 -74.5 | @ -12 1.5 -74.5 Box 5 3 3
CanyonRoad/SlotCanyon/@StaticBody3D@ S1,0 0 0 0 | @ 0 0 0 Faces 4.611023 2.352393 4.753537
CanyonRoadPad A0,2 76 0 17.5 | @ 76 1.5 17.5 Box 5 3 3
ClimbTrack/ShieldVolcano/@StaticBody3D@ S1,0 0 0 0 | @ 0 0 0 Faces 4.959259 3.409862 3.207802
ClimbTrackPad A0,2 52 0 77.5 | @ 52 1.5 77.5 Box 5 3 3
PolarTrack/PolarLandmark/IceFan/@StaticBody3D@ S1,0 0 0 0 | @ 0 0 0 Faces 0.725044 2.885215 0.749405
PolarTrackPad A0,2 -76 0 29.5 | @ -76 1.5 29.5 Box 5 3 3
NoticeBoardPad A0,2 1.5 0 17.5 | @ 1.5 1.5 17.5 Box 7 3 7
BiomeMarkers/Sign_lab_quarter A8,0 -38.3 0.011328 -29 | @ -38.3 0.911328 -29 Box 1.5 1.8 0.4
BiomeMarkers/Sign_badlands A8,0 71.7 0.740625 21 | @ 71.7 1.640625 21 Box 1.5 1.8 0.4
BiomeMarkers/Sign_basalt_ridge A8,0 30.7 0.089453 -17 | @ 30.7 0.989453 -17 Box 1.5 1.8 0.4
BiomeMarkers/Sign_frost_flats A8,0 2.7 1.600391 -78 | @ 2.7 2.500391 -78 Box 1.5 1.8 0.4
BiomeMarkers/Sign_landing_field A8,0 2.7 1.549219 87 | @ 2.7 2.449219 87 Box 1.5 1.8 0.4
BasaltDressing/Landmarks/CooledFlow/HoverHint A8,0 52 4.933594 -38 | @ 52 5.604531 -38 Box 10 3.771875 10
BasaltDressing/Landmarks/LaneMarker_0_-1/HoverHint A8,0 42.28848 1.497962 -20.79137 | @ 42.28848 1.755462 -20.79137 Box 0.33 0.645 0.33
BasaltDressing/Landmarks/LaneMarker_0_1/HoverHint A8,0 41.62589 2.664589 -26.75467 | @ 41.62589 2.922089 -26.75467 Box 0.33 0.645 0.33
BasaltDressing/Landmarks/LaneMarker_1_-1/HoverHint A8,0 47.65548 1.892724 -21.92438 | @ 47.65548 2.150224 -21.92438 Box 0.33 0.645 0.33
BasaltDressing/Landmarks/LaneMarker_1_1/HoverHint A8,0 46.00716 3.060416 -27.69352 | @ 46.00716 3.317916 -27.69352 Box 0.33 0.645 0.33
BasaltDressing/Landmarks/LaneMarker_2_-1/HoverHint A8,0 53.83876 2.181976 -24.824 | @ 53.83876 2.439476 -24.824 Box 0.33 0.645 0.33
BasaltDressing/Landmarks/LaneMarker_3_-1/HoverHint A8,0 56.70607 2.659637 -28.92016 | @ 56.70607 2.917137 -28.92016 Box 0.33 0.645 0.33
FrostDressing/Landmarks/ProbeMast/HoverHint A8,0 12 0.246094 -110 | @ 13.00629 4.980329 -110 z-12 Box 0.65 9.68 0.65
RelayArchLandmarks/RelayMast/HoverHint A8,0 -70 0 -70 | @ -70 8.75 -70 Box 3 17.5 3 | @ -68 15.5 -68 Box 3 3 3
RelayArchLandmarks/ArchHill/HoverHint A8,0 63 3.375 3 | @ 63 4.558154 3 Box 3.5 3 2.5
LandingDressing/Terminal/TerminalClick A8,0 7.5 0 100 | @ 7.5 1.241572 100 Box 1.2 1.568418 1
LandingDressing/Landmarks/ScrapHeap/HoverHint A8,0 15 0.943359 114.5 | @ 15 1.393359 114.5 Box 2.5 1.1 2
LandingDressing/Landmarks/ScrapCargo/HoverHint A8,0 20.5 0.342578 109.4 y23 | @ 20.5 0.942578 109.4 Box 2.8 1.4 2.8
LandingDressing/Landmarks/ScrapTank/HoverHint A8,0 18 1.230469 116.5 | @ 18 1.980469 116.5 Box 2 1.7 2
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 -102 1.074219 -70 | @ -102 1.074219 -70 Box 2.5 2.5 3 off
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 102 1.191406 -58 | @ 102 1.191406 -58 Box 3.5 1 2
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 50 6.09375 -54 | @ 50 6.09375 -54 Box 3 2.5 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 26 3.359375 -50 | @ 26 3.359375 -50 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 66 3.492188 -46 | @ 66 3.492188 -46 Box 2 1.5 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 26 2.816406 -42 | @ 26 2.816406 -42 Box 2 1.5 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 34 5.132813 -42 | @ 34 5.132813 -42 Box 3 2.5 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 30 3.449219 -38 | @ 30 3.449219 -38 Box 2 1.5 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 70 2.636719 -34 | @ 70 2.636719 -34 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 70 2.191406 -30 | @ 70 2.191406 -30 Box 3 2.5 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 66 1.300781 -22 | @ 66 1.300781 -22 Box 3 2.5 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 70 1.300781 -18 | @ 70 1.300781 -18 Box 3 2.5 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 90 2.148438 -18 | @ 90 2.148438 -18 Box 2.5 2 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 58 2.4375 -10 | @ 58 2.4375 -10 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 62 2.484375 -10 | @ 62 2.484375 -10 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 106 1.542969 6 | @ 106 1.542969 6 Box 3.5 2 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 110 2.160156 26 | @ 110 2.160156 26 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 82 2.515625 34 | @ 82 2.515625 34 Box 3.5 2 2.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 106 1.785156 70 | @ 106 1.785156 70 Box 2.5 2 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 106 2.074219 74 | @ 106 2.074219 74 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 118 1.957031 74 | @ 118 1.957031 74 Box 2 1 3.5
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 70 2.6875 86 | @ 70 2.6875 86 Box 2.5 2.5 3
SurfaceScatter/BigScatter/@StaticBody3D@ S1,0 -70 2.234375 94 | @ -70 2.234375 94 Box 2.5 2.5 3
TownFronts/Noodles/Solid S1,0 -25 2.641933 50 y5 | @ -25 3.141933 50 y5 Box 4 3.8 3.12
TownFronts/Hats/Solid S1,0 -20 1.588792 48 y15 | @ -20 2.088792 48 y15 Box 3.32 3.8 3
TownFronts/Tea/Solid S1,0 25.2 1.671038 57.8 y25 | @ 25.2 2.171038 57.8 y25 Can 1.6 3.8
TownFronts/Bread/Solid S1,0 14 1.566071 59 y75 | @ 14 2.066072 59 y75 Box 3.92 3.8 2.9
TownFronts/Radios/Solid S1,0 26.5 2.487815 41 y35 | @ 26.5 2.987815 41 y35 Box 3.86 3.8 2.88
TownFronts/Flowers/Solid S1,0 27.5 2.703959 51 y35 | @ 27.5 3.203959 51 y35 Box 3.88 3.8 3.02
TownFronts/Lamps/Solid S0,0 33 3.66937 40.5 y55 | @ 33 4.169371 40.5 y55 Box 3.8 3.8 3.1
TownFronts/Rowan/Solid S1,0 -54 3.368079 62 y5 | @ -54 3.868079 62 y5 Box 3.66 3.8 3.08
TownFronts/Honey/Solid S1,0 -54 2.004340 72 y77 | @ -54 2.504340 72 y77 Box 3.08 3.8 3.3
LostNails/Post S1,0 11.6 0 18.4 | @ 11.6 0.95 18.4 Box 0.62 1.9 0.62
LostNails/Board S1,0 14.9 0 18.75 | @ 14.9 1.475 18.75 Box 3.6 2.95 0.68
ProjectBoard/Body S0,0 7.5 1.754297 54.8 y45 | @ 7.5 2.754297 54.8 Box 2.3 2 0.55
@Node3D@/@StaticBody3D@ S1,1 26.4 0 -0.55 | @ 26.4 0.5 -0.55 Box 0.7 1 0.4
GlowGnats/Tree/Shelf S1,1 29 0 7 y45 | @ 29 0.7 7 Box 1.35 1.4 0.74
CoffeeTruckView/Truck/TruckSolid S0,0 0 0 0 | @ 0 1.2 0 Box 2.2 2.4 4.4
SecondHelping S5,0 13 0.0078125 33 y-90 | @ 13 0.8078125 33 Box 1.8 1.6 1.4
TryoutCorner/Rack/Solid S0,0 9.6 0 26.3 y-135 | @ 9.6 0.95 26.3 Box 1.8 1.9 0.3
TryoutCorner/Bench/Solid S0,0 9.9 0 27.35 y-135 | @ 9.9 0.45 27.35 Box 1.2 0.9 0.62
TryoutCorner/Crate/Solid S0,0 11.9 0 25.7 y-100 | @ 11.9 0.2 25.7 Box 1.2 0.4 0.75
TryoutCorner/Nettie/Solid S0,0 11.1 0 26.4 y-135 | @ 11.1 0.7 26.4 Box 0.5 1.4 0.5
TryoutCorner/SquareUmbrellas/Umbrella0/Solid S0,0 11 0 23.2 y-20 | @ 11 0.5 23.2 Box 0.93 1 0.93
TryoutCorner/SquareUmbrellas/Umbrella1/Solid S0,0 15.4 0.004844 30.6 y-70 | @ 15.4 0.504844 30.6 Box 0.93 1 0.93
TryoutCorner/SquareUmbrellas/Umbrella2/Solid S0,0 10 0.013281 39.6 y-120 | @ 10 0.513281 39.6 Box 0.93 1 0.93
TryoutCorner/SquareUmbrellas/DustMeter/Solid S0,0 13.6 0 24.2 y-135 | @ 13.6 0.8 24.2 Box 0.5 1.6 0.4
TryoutCorner/BootWasher/Big/Solid S0,0 -2.6 -0.192188 -42.4 y-135 | @ -2.6 0.607812 -42.4 Box 1.8 1.6 1.4
TryoutCorner/BootWasher/Little/Solid S0,0 -3.8 -0.157813 -41.2 y-135 | @ -3.8 0.267187 -41.2 Box 0.5 0.85 0.45
FarmFuelStation/FarmFuelTank S5,0 -16 0 4 | Shape -16 0.7 4 Box 2 1.4 1.1
FarmFuelStation/FarmFuelPump S5,0 -14.5 0 4 | Shape -14.5 0.75 4 Box 0.6 1.5 0.5
"""

## The deep water of the river: one body and one box to every half meter of z. A row starts with its
## first z, then has x, y and width of each box; every box is 4 m high and 0.5 m long.
const DEEP_WATER: String = """
-32.75: -50 0.9 2, -50 0.9 3, -50 0.9 4, -50 0.9 4, -50 0.89744 4, -50 0.892321 4, -50 0.887836 4, -50 0.883988 4, -50.25 0.880244 3.5
-28.25: -50.25 0.876958 3.5, -50.25 0.873771 3.5, -50.25 0.870682 3.5, -50.25 0.867633 3.5, -50.5 0.864437 3, -50.75 0.861179 3.5, -50.75 0.858124 3.5, -50.75 0.855041 3.5, -51 0.851579 3
-23.75: -51.25 0.843837 3.5, -51.25 0.834408 3.5, -51.5 0.823554 4, -51.75 0.812984 3.5, -52 0.802825 4, -52.25 0.792082 4.5, -52.25 0.784011 4.5, -52.75 0.772012 4.5, -52.75 0.763649 4.5
-19.25: -53 0.75356 5, -53 0.745228 5, -53.5 0.732712 5, -53.5 0.724853 5, -53.75 0.714596 5.5, -54 0.705783 5, -54.5 0.697912 6, -54.5 0.694178 6, -54.75 0.690931 5.5
-14.75: -54.75 0.688041 5.5, -54.75 0.684706 4.5, -54.5 0.680582 4, -54.5 0.676861 4, -55 0.673437 3
-4.75: -52.75 0.644687 4.5, -52.75 0.644062 4.5, -52.75 0.643403 4.5, -52.75 0.642708 4.5, -52.75 0.642162 5.5, -52.75 0.641764 6.5, -52.75 0.641348 6.5, -51.75 0.640355 5.5, -51.5 0.639789 6
-0.25: -51 0.639086 5, -50.75 0.638529 5.5, -50.5 0.637979 5, -50.25 0.637432 5.5, -50 0.63689 5, -49.75 0.636362 4.5, -49.5 0.635817 4, -49.5 0.635392 4, -49.5 0.634974 3
4.25: -49.75 0.634685 2.5, -50 0.634379 1
12.75: -42.75 0.621492 1.5, -43 0.62089 2, -43.25 0.620245 2.5, -43.25 0.619211 2.5, -43.5 0.617922 3, -43.5 0.616585 3, -43.5 0.615268 3, -43.5 0.613964 3, -43.5 0.612673 3
17.25: -43.5 0.611391 3, -43.5 0.610118 3, -43.5 0.608859 3, -43.75 0.607483 3.5, -43.75 0.606229 3.5, -43.75 0.604997 3.5, -44 0.603596 4, -44.5 0.601875 4, -44.5 0.600733 4
21.75: -44.75 0.59933 4.5, -45.5 0.597125 5, -46 0.595454 5, -46.5 0.59385 6, -47 0.592334 6, -47.5 0.590857 6, -48.5 0.588588 6, -49.25 0.586773 6.5, -49.75 0.585395 6.5
26.25: -50.5 0.583591 6, -51.25 0.581768 6.5, -52 0.579933 6, -52.75 0.578091 6.5, -53.5 0.576257 6, -54 0.574848 6, -55 0.572625 6, -55.5 0.571236 6, -56 0.569844 6
30.75: -57 0.567651 6, -57.5 0.566269 6, -58.25 0.564487 5.5, -58.75 0.563096 5.5, -59.25 0.561698 5.5, -60 0.55993 5, -60.5 0.558556 5, -61 0.557182 5, -61.75 0.555491 5.5
35.25: -62 0.554485 5, -62.75 0.552817 5.5, -63 0.551812 5, -63.5 0.55048 5, -64 0.549137 5, -64.5 0.547797 5, -65 0.546441 5, -65.5 0.545082 5, -66 0.543703 5
39.75: -66 0.542932 5, -66.5 0.541514 5, -67 0.540069 5, -67.25 0.538927 4.5, -67.75 0.537475 4.5, -68 0.536292 5, -68.25 0.535107 4.5, -68.5 0.533918 5, -69 0.532446 5
44.25: -69 0.531484 5, -69.5 0.53002 5, -69.5 0.529038 5, -70 0.527575 5, -70 0.526553 5, -70.5 0.52512 5, -70.5 0.524085 5, -70.5 0.523038 5, -71 0.521618 5
48.75: -71 0.520539 5, -71 0.519455 5, -71.25 0.518267 5.5, -71.25 0.51716 5.5, -71.25 0.516022 5.5, -71.5 0.514712 6, -71.5 0.513531 6, -71.75 0.512313 6.5, -71.5 0.511572 7
53.25: -71.5 0.510573 7, -71.75 0.509475 7.5, -71.5 0.508396 8, -71.5 0.507304 8, -71.5 0.506207 8, -71.5 0.505104 9, -71.5 0.503991 9, -71.5 0.502868 9, -71.5 0.50173 9
57.75: -71.5 0.500577 9, -71.5 0.5 9, -71.25 0.5 9.5, -71.25 0.5 9.5, -71.25 0.5 9.5, -71 0.5 10, -71 0.5 11, -71 0.5 11, -70.75 0.5 11.5
62.25: -70.75 0.5 11.5, -70.75 0.5 11.5, -70.5 0.5 12, -70.75 0.5 12.5, -70.75 0.5 12.5, -70.5 0.5 13, -70.5 0.5 13, -70.5 0.5 13, -70.5 0.5 13
66.75: -70.5 0.5 13, -70.5 0.5 13, -70.5 0.5 12, -70.5 0.5 12, -70.5 0.5 12, -70.5 0.5 11, -70.5 0.5 10, -70.5 0.5 10, -70.5 0.5 9
71.25: -70.5 0.5 8, -70.5 0.5 6, -70.5 0.5 3
"""
const FORMS: Dictionary[String, String] = {"Box": "BoxShape3D", "Hull": "ConvexPolygonShape3D",
	"Faces": "ConcavePolygonShape3D", "Heights": "HeightMapShape3D", "Can": "CylinderShape3D"}
const KINDS: Dictionary[String, String] = {"S": "StaticBody3D", "A": "Area3D", "C": "CharacterBody3D"}

## The two posts of the underground lift from its middle, mended and broken: [place, box size].
const LIFT_POSTS: Dictionary[bool, Array] = {
	true: [[Vector3(-1.0, 1.4, -1.0), Vector3(0.36, 2.8, 0.36)], [Vector3(1.0, 1.4, -1.0), Vector3(0.36, 2.6, 0.36)]],
	false: [[Vector3(-1.0, 1.4, -1.0), Vector3(0.36, 2.8, 0.36)], [Vector3(1.5, 1.0, -1.0), Vector3(0.8, 2.6, 0.36)]],
}
## The layer of things that stop walkers underground, but not rovers or picks.
const LIFT_LAYER: int = 16


func _swept(node: Node) -> bool:
	return not (node is TerrainGround or node is RoadSurface or node is CharacterBody3D or node is GPUParticles3D or node is GridMap)


func _collect(node: Node, out: Array[Array]) -> void:
	if not _swept(node) or (node is Node3D and not (node as Node3D).visible):
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append([node, (node as MeshInstance3D).mesh])
	elif node is CSGShape3D and (node as CSGShape3D).is_root_shape():
		out.append([node, (node as CSGShape3D).bake_static_mesh()])
		return
	for child: Node in node.get_children():
		_collect(child, out)


## [grid square] -> [[height, mesh path], ...] for every level face that looks up.
func _floors(farm: Node, region: Rect2 = Rect2()) -> Dictionary[Vector2i, Array]:
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var meshes: Array[Array] = []
	_collect(world, meshes)
	var cache: Dictionary[Vector2i, float] = {}
	var out: Dictionary[Vector2i, Array] = {}
	for entry: Array in meshes:
		var node: Node3D = entry[0]
		var mesh: Mesh = entry[1]
		if mesh == null:
			continue
		var place: Transform3D = node.global_transform
		var box: AABB = place * mesh.get_aabb()
		if region.has_area() and not region.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z), true):
			continue
		var ground: float = RoadSurface.ground_m(Vector2(box.get_center().x, box.get_center().z), {}, cache)
		if box.position.y > ground + 2.0 or box.size.x * box.size.z < PATCH_M2:
			continue
		var label: String = str(world.get_path_to(node))
		for surface: int in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays: Array = mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for i: int in range(0, order.size() - 2, 3):
				_rasterise(points[order[i]], points[order[i + 1]], points[order[i + 2]], label, cache, out)
	return out


func _rasterise(a: Vector3, b: Vector3, c: Vector3, label: String, cache: Dictionary[Vector2i, float], out: Dictionary[Vector2i, Array]) -> void:
	# Godot winds front faces clockwise, so an upward face has a cross product that points down.
	if maxf(absf(a.y - b.y), absf(a.y - c.y)) > 0.002 or (b - a).cross(c - a).y >= 0.0:
		return
	var flat: Array[Vector2] = [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]
	var ground: float = RoadSurface.ground_m(flat[0], {}, cache)
	if a.y > ground + FLOOR_TOP_M or a.y < ground - FLOOR_TOP_M:
		return
	var low := Vector2i((flat[0].min(flat[1]).min(flat[2]) / GRID_M).floor())
	var high := Vector2i((flat[0].max(flat[1]).max(flat[2]) / GRID_M).ceil())
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var square := Vector2i(x, z)
			if not Geometry2D.point_is_inside_triangle((Vector2(square) + Vector2.ONE * 0.503) * GRID_M, flat[0], flat[1], flat[2]):
				continue
			if not out.has(square):
				out[square] = []
			out[square].append([a.y, label])


## Whether the ground slopes so much here that a level face crosses it in one clean line, as
## the river does at its banks. Only faces that run along each other flicker.
func _steep(square: Vector2i, cache: Dictionary[Vector2i, float]) -> bool:
	var at: Vector2 = (Vector2(square) + Vector2.ONE * 0.5) * GRID_M
	var rise := Vector2(
		RoadSurface.ground_m(at + Vector2(0.2, 0.0), {}, cache) - RoadSurface.ground_m(at - Vector2(0.2, 0.0), {}, cache),
		RoadSurface.ground_m(at + Vector2(0.0, 0.2), {}, cache) - RoadSurface.ground_m(at - Vector2(0.0, 0.2), {}, cache))
	return rise.length() / 0.4 > STEEP


## Whether this is only the river's water meeting its own bank. Nothing else gets the leave.
func _is_waterline(names: Array[String], square: Vector2i, cache: Dictionary[Vector2i, float]) -> bool:
	return names[0].contains("WestRiver/SoftWater") and names[1] == "ground" and (_steep(square, cache) or _under_bank(square))


## Whether the river's solid bank strip lies over this spot. The strip slopes with the land, so
## it is no floor itself, but nothing shows through it.
func _under_bank(square: Vector2i) -> bool:
	var at: Vector2 = (Vector2(square) + Vector2.ONE * 0.5) * GRID_M
	return RiverLook.bank_cover(at, WestRiver.shore_m(at)) >= 0.95


## The highest face of each thing, highest first: one mesh's own two faces must not hide the next thing down.
func _one_a_label(levels: Array) -> Array:
	var top: Dictionary = {}
	for level: Array in levels:
		if not top.has(level[1]) or level[0] > top[level[1]][0]:
			top[level[1]] = level
	var out: Array = top.values()
	out.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	return out


## "what over what" -> the area in square metres that lies too close to call.
func _clashes(farm: Node) -> Dictionary[String, float]:
	return _clashes_in(_floors(farm))


func _clashes_in(floors: Dictionary[Vector2i, Array]) -> Dictionary[String, float]:
	var cache: Dictionary[Vector2i, float] = {}
	var found: Dictionary[String, float] = {}
	for square: Vector2i in floors:
		var ground: float = RoadSurface.ground_m((Vector2(square) + Vector2.ONE * 0.5) * GRID_M, {}, cache)
		var levels: Array = floors[square] + [[ground, "ground"]]
		levels = _one_a_label(levels)
		# Only what shows from above can flicker.
		if levels[0][0] - levels[1][0] < CLOSE_M:
			var names: Array[String] = [levels[0][1], levels[1][1]]
			names.sort()
			if _is_waterline(names, square, cache):
				continue
			var key: String = "%s / %s" % names
			found[key] = found.get(key, 0.0) + GRID_M * GRID_M
	return found


## Other slices' rocks, ice and clutter. They are not floors, though a chunk may have a level top.
## Only these three clash with the ground in the farm now (the arch rock, an ice chunk and a dust-devil
## track); a scatter piece over a real floor is still a fault.
const SCATTER: Array[String] = ["HillDressing", "FrostDressing", "EnvDressing"]


## The farm scene, kept only while `check` runs.
func _with_farm(check: Callable) -> Variant:
	LookHelper.forget_models()
	GameState.new_farm()
	# A new farm rolls its own seed, and the rocks move with it.
	GameState.world_seed = WORLD_SEED
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var result: Variant = check.call(farm)
	farm.free()
	GameState.new_farm()
	LookHelper.forget_models()
	return result


func test_no_floor_flickers() -> String:
	var found: Variant = _with_farm(_clashes)
	if not found is Dictionary:
		return "The sweep did not finish"
	for pair: String in found:
		# A patch of scatter over the bare ground is that slice's own business; over a floor it is ours.
		var over_ground: bool = pair.ends_with(" / ground") and SCATTER.any(func(part: String) -> bool: return pair.contains(part))
		if found[pair] >= PATCH_M2 and not over_ground:
			return "%s share %.2f m2 of one height" % [pair, found[pair]]
	return ""


## Reuse the farm, including the other meshes around the lake. Only the lake changes.
func test_pucker_floors_at_every_later_stage() -> String:
	return _with_farm(_pucker_floors)


func _pucker_floors(farm: Node) -> String:
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var lake: PuckerLake = farm._pucker_lake
	var prefix: String = str(world.get_path_to(lake)) + "/"
	var view := lake.view as PuckerLook.View
	for mark: String in ["q2", "q3", "q4", "refuge", "q5", "log", "drains", "door", "door_off", "q6", "q7"]:
		for home: String in ([""] if mark in ["q2", "q3", "q4"] else ["cove", "drip"]):
			GameState.pucker_state = {"mark": mark, "day": 1}
			if mark == "door_off":
				GameState.pucker_state = {"mark": "door", "day": 1, "fan_off": true}
			if home != "":
				GameState.pucker_state["refuge"] = home
			lake._on_farm_loaded()
			var feature: String = "refuge_drip" if home == "drip" else "refuge"
			if mark in ["door", "door_off", "q6", "q7"] and not view._features.has("fan"):
				return "Fan 9 is missing at %s %s." % [mark, home]
			if not view._features.has("blue_fan") or (home != "" and not view._features.has(feature)) or (mark == "q7" and not view._features.has("umbrellas")):
				return "Missing lake parts at %s %s." % [mark, home]
			var ring := lake.find_child("FloatRing", true, false) as PuckerProps
			if (ring != null) != (mark == "q7"):
				return "Wrong float ring at %s %s." % [mark, home]
			if ring != null:
				var meshes: Array[Array] = []
				_collect(ring, meshes)
				if meshes.is_empty() or ring.global_basis.y.is_equal_approx(Vector3.UP):
					return "The sweep needs the tilted ring by the dock."
			var floors: Dictionary[Vector2i, Array] = _floors(farm, PuckerLake.BOUNDS)
			var saw_lake: bool = false
			for levels: Array in floors.values():
				for level: Array in levels:
					if str(level[1]).begins_with(prefix):
						saw_lake = true
						break
				if saw_lake:
					break
			if not saw_lake:
				return "The sweep missed the lake at %s %s." % [mark, home]
			var found: Dictionary = _clashes_in(floors)
			for pair: String in found:
				if pair.contains(prefix) and found[pair] >= PATCH_M2:
					return "%s %s: %s share %.2f m2 of one height" % [mark, home, pair, found[pair]]
	return ""


## A level square that looks up, put in the farm for the sweep to find.
func _add_floor(world: Node, title: String, size: Vector2, at: Vector3) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var floor_part := MeshInstance3D.new()
	floor_part.name = title
	floor_part.mesh = mesh
	world.add_child(floor_part)
	floor_part.global_position = at
	return floor_part


## The sweep has to be able to see the fault it guards against.
func test_the_sweep_sees_a_known_fault() -> String:
	return _with_farm(_known_faults)


func _known_faults(farm: Node) -> String:
	var world: Node = farm.get_node(WORLD)
	var before: Dictionary[String, float] = _clashes(farm)
	# Half a meter over open ground: 1.2 x 1.0 m and 1.0 x 0.6 m, 4 mm apart, 0.7 x 0.6 m of them shared.
	var at := Vector3(8.0, RoadSurface.ground_m(Vector2(8.0, 20.0), {}, {}) + 0.5, 20.0)
	_add_floor(world, "KnownLow", Vector2(1.2, 1.0), at)
	var high: MeshInstance3D = _add_floor(world, "KnownHigh", Vector2(1.0, 0.6), at + Vector3(0.4, 0.004, 0.0))
	var after: Dictionary[String, float] = _clashes(farm)
	var shared: float = after.get("KnownHigh / KnownLow", 0.0)
	if not is_equal_approx(shared, 0.42):
		return "The sweep found %.2f m2 of the known 0.42 m2 clash" % shared
	after.erase("KnownHigh / KnownLow")
	if after != before:
		return "The known clash changed what else is found: %s against %s" % [after, before]
	# Two centimeters apart is no fault.
	high.global_position.y = at.y + 0.02
	if _clashes(farm) != before:
		return "Floors 2 cm apart count as a clash"
	# The bay floor was the fault this sweep was made for: it lay level with the ground before it was raised.
	var bay: Node3D = world.get_node("BramBay/Visual")
	bay.position.y -= CuteFloors.BAY_LIFT_M
	var area: float = 0.0
	var found: Dictionary[String, float] = _clashes(farm)
	for pair: String in found:
		if pair.contains("BramBay") or pair.contains("RoverPadModel"):
			area += found[pair]
	return "" if area > 5.0 else "Expected the old bay floor clash, found %.2f m2" % area


var _numberless: RegEx = RegEx.create_from_string("(@[A-Za-z0-9]+@)\\d+")


## What a shape is and how big, so a look cannot swap in a larger one unseen.
func _shape_size(shape: Shape3D) -> Variant:
	if shape is BoxShape3D:
		return (shape as BoxShape3D).size
	if shape is SphereShape3D:
		return (shape as SphereShape3D).radius
	if shape is CylinderShape3D:
		return Vector2((shape as CylinderShape3D).radius, (shape as CylinderShape3D).height)
	if shape is CapsuleShape3D:
		return Vector2((shape as CapsuleShape3D).radius, (shape as CapsuleShape3D).height)
	return shape.get_debug_mesh().get_aabb().size


## Everything solid in the farm: path -> what it is, where it stands, how big and what it hits.
func _solids(farm: Node) -> Array:
	var out: Array = []
	for node: Node in farm.find_children("*", "", true, false):
		# Godot numbers the nodes it names itself (@CollisionShape3D@2109): the number differs on every build.
		var entry: Array = [_numberless.sub(str(farm.get_path_to(node)), "$1", true), node.get_class(), (node as Node3D).global_transform if node is Node3D else Transform3D.IDENTITY]
		if node is CollisionObject3D:
			entry.append_array([(node as CollisionObject3D).collision_layer, (node as CollisionObject3D).collision_mask])
		elif node is CollisionShape3D:
			var shape: Shape3D = (node as CollisionShape3D).shape
			entry.append_array([(node as CollisionShape3D).disabled, shape.get_class() if shape != null else "", _shape_size(shape) if shape != null else null])
		elif node is CSGShape3D and (node as CSGShape3D).use_collision:
			entry.append_array([(node as CSGShape3D).collision_layer, (node as CSGShape3D).collision_mask])
		else:
			continue
		out.append(entry)
	return out


## A turn as it is written in SOLIDS.
func _turn(text: String) -> Basis:
	var axis: Vector3 = {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}[text[0]]
	return Basis(axis, deg_to_rad(text.substr(1).to_float()))


## SOLIDS and DEEP_WATER as `_solids` gives them.
func _written_solids() -> Array:
	var out: Array = []
	for row: String in SOLIDS.strip_edges().replace("\n\t|", " |").split("\n"):
		if row == "DEEP":
			out.append_array(_written_deep_water())
			continue
		var parts: PackedStringArray = row.split(" | ")
		var words: PackedStringArray = parts[0].split(" ")
		var path: String = WORLD + words[0]
		var turn: Basis = _turn(words[5]) if words.size() > 5 else Basis.IDENTITY
		var layers: PackedStringArray = words[1].substr(1).split(",")
		out.append([path, KINDS[words[1][0]], Transform3D(turn, _written_point(words, 2)), layers[0].to_int(), layers[1].to_int()])
		for part: String in parts.slice(1):
			words = part.split(" ")
			var title: String = "@CollisionShape3D@" if words[0] == "@" else words[0]
			var own: bool = not FORMS.has(words[4])
			var form: int = 5 if own else 4
			var size: Variant = Vector2(words[form + 1].to_float(), words[form + 2].to_float()) if words[form] == "Can" else _written_point(words, form + 1)
			out.append([path + "/" + title, "CollisionShape3D", Transform3D(_turn(words[4]) if own else turn, _written_point(words, 1)),
				words[-1] == "off", FORMS[words[form]], size])
	return out


func _written_point(words: PackedStringArray, from: int) -> Vector3:
	return Vector3(words[from].to_float(), words[from + 1].to_float(), words[from + 2].to_float())


func _written_deep_water() -> Array:
	var out: Array = []
	var number: int = 0
	for row: String in DEEP_WATER.strip_edges().split("\n"):
		var z: float = row.get_slice(": ", 0).to_float()
		for box: String in row.get_slice(": ", 1).split(", "):
			var words: PackedStringArray = box.split(" ")
			number += 1
			var path: String = WORLD + "WestRiver/Deep" + (str(number) if number > 1 else "")
			var place := Transform3D(Basis.IDENTITY, Vector3(words[0].to_float(), words[1].to_float(), z))
			out.append([path, "StaticBody3D", place, 1, 0])
			out.append([path + "/@CollisionShape3D@", "CollisionShape3D", place, false, "BoxShape3D", Vector3(words[2].to_float(), 4.0, 0.5)])
			z += 0.5
	return out


func test_nothing_solid_moves_with_the_look() -> String:
	var written: Array = _written_solids()
	var real: Array = _with_farm(_solids)
	# Which thing it is comes before how many there are, so a new or missing one is named.
	for i: int in mini(written.size(), real.size()):
		var before: Array = written[i]
		var after: Array = real[i]
		if before[0] != after[0] or before[1] != after[1]:
			return "Other solid things stand: %s (%s) is written, %s is there" % [before[0], before[1], after]
		if not (before[2] as Transform3D).is_equal_approx(after[2]):
			return "%s moved from %s to %s" % [before[0], before[2], after[2]]
		# Position is checked above; the rest is shape, size, layers and switches.
		if before.size() != after.size():
			return "%s changed: %s is written, %s is there" % [before[0], before.slice(3), after.slice(3)]
		# A hull's size is read off its debug mesh, which the engine builds in steps of about a
		# 10,000th of its width. Machines round those differently.
		var hull: bool = before.size() > 4 and before[4] is String and before[4] == "ConvexPolygonShape3D"
		for part: int in range(3, before.size()):
			if typeof(before[part]) == TYPE_VECTOR3 and typeof(after[part]) == TYPE_VECTOR3 and hull:
				var off: Vector3 = ((before[part] as Vector3) - (after[part] as Vector3)).abs()
				if off[off.max_axis_index()] > HULL_M:
					return "%s changed: %s is written, %s is there" % [before[0], before.slice(3), after.slice(3)]
			elif typeof(before[part]) != typeof(after[part]) or not _same(before[part], after[part]):
				return "%s changed: %s is written, %s is there" % [before[0], before.slice(3), after.slice(3)]
	return "" if written.size() == 1037 and real.size() == 1037 else "%d solid things are written and %d stand, not 1037" % [written.size(), real.size()]


func _same(left: Variant, right: Variant) -> bool:
	if left is float or left is Vector2 or left is Vector3:
		return is_equal_approx(left, right) if left is float else left.is_equal_approx(right)
	return left == right


## [position, disabled, layers, box size] of every collider of the underground lift.
func _lift_colliders(repaired: bool) -> Array:
	var props := ZoneDepthProps.new()
	props.build_lift(0, repaired)
	var out: Array = []
	for shape: CollisionShape3D in props.find_children("*", "CollisionShape3D", true, false):
		var place: Vector3 = Vector3.ZERO
		for node: Node in [shape, shape.get_parent()]:
			place += (node as Node3D).position
		var body := shape.get_parent() as CollisionObject3D
		out.append([snappedf(place.x, 0.001), snappedf(place.y, 0.001), snappedf(place.z, 0.001), shape.disabled,
			body.collision_layer if body != null else -1, body.collision_mask if body != null else -1,
			(shape.shape as BoxShape3D).size if shape.shape is BoxShape3D else shape.shape])
	props.free()
	out.sort_custom(func(left: Array, right: Array) -> bool: return str(left) < str(right))
	return out


## The lift's posts stop walkers where they stand, mended or broken.
func test_the_lift_stops_walkers_at_its_posts() -> String:
	var zone: String = ZoneDepth.local_zone
	ZoneDepth.local_zone = ZoneDepth.ZONE
	var problem: String = ""
	if not ZoneDepth.local_zone in CoopWalkers.WALK_ZONES:
		problem = "The depth zone is not a walk zone, so the lift has no colliders to check"
	for repaired: bool in [true, false]:
		if problem != "":
			break
		var written: Array = []
		for post: Array in LIFT_POSTS[repaired]:
			var at: Vector3 = post[0]
			written.append([snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), false, LIFT_LAYER, 0, post[1]])
		written.sort_custom(func(left: Array, right: Array) -> bool: return str(left) < str(right))
		var real: Array = LookHelper.with_fresh_models(_lift_colliders.bind(repaired))
		if real != written:
			problem = "The lift's colliders are wrong (repaired %s): %s is written, %s is there" % [repaired, written, real]
	ZoneDepth.local_zone = zone
	return problem


func _posts(farm: Node) -> Dictionary:
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var out: Dictionary = {}
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node.get_parent() is RoadLamps or node.get_parent() is StationPlazas or node.get_parent() is ExitSignposts:
			var at: Vector3 = (node as Node3D).position
			out[str(world.get_path_to(node))] = Vector2(at.x, at.z)
	return out


## Every lamp and sign stands on its drawn spot, one to a spot.
func test_posts_stand_on_their_drawn_spots() -> String:
	var posts: Dictionary = _with_farm(_posts)
	var places: Array = posts.values()
	var expected: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		expected.append_array(DrawnPosts.lamps(id))
	for plaza: Dictionary in StationLayout.plazas():
		expected.append_array(DrawnPosts.plaza_lamps(plaza))
		expected.append(DrawnPosts.plaza_sign(plaza))
	for entry: Dictionary in ExitSignposts.signs():
		expected.append(DrawnPosts.exit_sign(entry))
	if expected.is_empty() or places.size() != expected.size():
		return "%d posts stand, expected %d" % [places.size(), expected.size()]
	for at: Vector2 in expected:
		var found: int = places.find_custom(func(place: Vector2) -> bool: return place.distance_to(at) < 0.001)
		if found < 0:
			return "No post of its own at %s" % at
		places.remove_at(found)
	return ""


## Only the river's water is let off, and only at its own bank.
func test_only_the_waterline_is_let_off() -> String:
	return _with_farm(func(_farm: Node) -> String:
		var cache: Dictionary[Vector2i, float] = {}
		var bank := Vector2i.MAX
		for x: int in range(-900, -600):
			if _under_bank(Vector2i(x, 500)):
				bank = Vector2i(x, 500)
				break
		if bank == Vector2i.MAX:
			return "no bank strip found on the river's west side"
		if not _is_waterline(["WestRiver/SoftWater", "ground"], bank, cache):
			return "the river's own waterline still counts"
		if _is_waterline(["Dock", "ground"], bank, cache):
			return "a floor beside the river is let off"
		if _is_waterline(["WestRiver/SoftWater", "ground"], Vector2i.ZERO, cache):
			return "water on level ground is let off"
		return "")

# Finished lots are absent from the new farm in SOLIDS. Each entry here is
# one body and its box, in the order _solids visits them.
const LOT_SOLIDS := {
	"wren": [Vector3(3.2, 3.7935, 3.2), Vector3(1.6, 0.7, 1.1)],
	"tobias": [Vector3(3.2, 3.7935, 3.2), Vector3(1.6, 1.3, 1.1)],
	"nook": [Vector3(3.6, 2.5, 0.6), Vector3(2, 0.5, 0.6)],
	"tea": [Vector3(2, 1, 2), Vector3.ONE * 0.6, Vector3.ONE * 0.6, Vector3.ONE * 0.6],
}

func test_finished_lot_solids() -> String:
	var lots := Structures.Lots.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lots)
	var why := ""
	for id: String in Structures.Lots.ROWS:
		for pick: String in Structures.Lots.ROWS[id].people:
			if not LOT_SOLIDS.has(pick): continue
			lots._build(id, pick)
			var home := lots.get_node(id + "/Home")
			var rows := _solids(home)
			var footprints := Structures.Lots.house_shapes(id, pick)
			if rows.size() != LOT_SOLIDS[pick].size() * 2:
				lots.free()
				return "Wrong solid count for " + pick
			for i: int in LOT_SOLIDS[pick].size():
				var body: Array = rows[i * 2]
				var shape: Array = rows[i * 2 + 1]
				var at: Vector3 = shape[2].origin
				if body[1] != "StaticBody3D" or body.slice(3) != [1, 0] or shape[1] != "CollisionShape3D" or shape[3] \
						or shape[4] != "BoxShape3D" or not shape[5].is_equal_approx(LOT_SOLIDS[pick][i]) \
						or not Vector2(at.x, at.z).is_equal_approx(footprints[i].get_center()):
					why = "Wrong body or box for %s at %d" % [pick, i]
			home.free()
	lots.free()
	return why
