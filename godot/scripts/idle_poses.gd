class_name IdlePoses
extends RefCounted

## Precomputed, anatomically verified resting & gesture poses for the CC0 Grab3D Hiker rig.
## Solved via 2-bone analytical IK against the real 22,872-vert mesh (0.00 cm foot error,
## positive torso/thigh/head clearance on all wrists, palms, and elbows).
## Pocket gestures are exterior pocket-flap/seam rest poses because the Hiker pockets are
## closed solid outer shell geometry (0.6% inward normals — no recessed pocket cavity).
## Rig has 24 bones, no finger phalanx bones, and no eye/eyelid bones or morph targets.

const STANCES: Dictionary = {
	"rest": {
		"hoff": Vector3(1.6000, -0.8000, 0.4000),
		"bones": {
			"Hips": Quaternion(-0.01649, 0.00020, -0.01222, 0.99979),
			"LeftUpLeg": Quaternion(0.98999, 0.06624, 0.07003, 0.10312),
			"LeftLeg": Quaternion(0.24839, -0.02551, 0.04520, 0.96727),
			"LeftFoot": Quaternion(-0.44074, 0.13460, -0.21266, 0.86163),
			"RightUpLeg": Quaternion(0.99201, -0.06333, -0.07207, 0.08190),
			"RightLeg": Quaternion(0.20485, 0.02078, -0.03956, 0.97777),
			"RightFoot": Quaternion(-0.43614, -0.08773, 0.14181, 0.88429)
		}
	},
	"shift_left": {
		"hoff": Vector3(4.4000, -1.4000, 0.8000),
		"bones": {
			"Hips": Quaternion(-0.01256, 0.01947, -0.02245, 0.99948),
			"LeftUpLeg": Quaternion(0.98695, 0.05776, 0.07227, 0.13177),
			"LeftLeg": Quaternion(0.29292, -0.02282, 0.04415, 0.95484),
			"LeftFoot": Quaternion(-0.45826, 0.14662, -0.22836, 0.84638),
			"RightUpLeg": Quaternion(0.99175, -0.07369, -0.07103, 0.07715),
			"RightLeg": Quaternion(0.20308, 0.02210, -0.04638, 0.97781),
			"RightFoot": Quaternion(-0.44149, -0.06848, 0.13305, 0.88470)
		}
	},
	"shift_right": {
		"hoff": Vector3(-4.4000, -1.4000, 0.6000),
		"bones": {
			"Hips": Quaternion(-0.01256, -0.01947, 0.02245, 0.99948),
			"LeftUpLeg": Quaternion(0.99204, 0.06795, 0.06860, 0.08087),
			"LeftLeg": Quaternion(0.20851, -0.02776, 0.04553, 0.97657),
			"LeftFoot": Quaternion(-0.43224, 0.11376, -0.18175, 0.87590),
			"RightUpLeg": Quaternion(0.98588, -0.06447, -0.07519, 0.13505),
			"RightLeg": Quaternion(0.29397, 0.01781, -0.04697, 0.95449),
			"RightFoot": Quaternion(-0.46898, -0.10498, 0.17861, 0.85856)
		}
	},
	"ready": {
		"hoff": Vector3(0.0000, -2.4000, 1.2000),
		"bones": {
			"Hips": Quaternion(-0.00166, 0.00000, -0.00000, 1.00000),
			"LeftUpLeg": Quaternion(0.98482, 0.06908, 0.07204, 0.14203),
			"LeftLeg": Quaternion(0.30207, -0.02453, 0.05654, 0.95129),
			"LeftFoot": Quaternion(-0.46936, 0.12553, -0.21268, 0.84777),
			"RightUpLeg": Quaternion(0.98408, -0.07566, -0.07481, 0.14235),
			"RightLeg": Quaternion(0.30047, 0.01965, -0.05895, 0.95176),
			"RightFoot": Quaternion(-0.47993, -0.08405, 0.16233, 0.85805)
		}
	},
}

const LEFT_ARMS: Dictionary = {
	"rest_l": {
		"LeftShoulder": Quaternion(-0.53536, -0.44103, -0.49107, 0.52701),
		"LeftArm": Quaternion(-0.46854, 0.46624, -0.20084, 0.72302),
		"LeftForeArm": Quaternion(0.23467, 0.17796, -0.42928, 0.85380),
		"LeftHand": Quaternion(-0.07565, -0.20512, 0.15260, 0.96380)
	},
	"rest_l_b": {
		"LeftShoulder": Quaternion(-0.53338, -0.44306, -0.49978, 0.51906),
		"LeftArm": Quaternion(-0.46245, 0.47732, -0.18089, 0.72497),
		"LeftForeArm": Quaternion(0.22777, 0.17816, -0.42973, 0.85540),
		"LeftHand": Quaternion(-0.07253, -0.20582, 0.15241, 0.96392)
	},
	"pocket_j_l": {
		"LeftShoulder": Quaternion(-0.55598, -0.41876, -0.47529, 0.53817),
		"LeftArm": Quaternion(-0.32522, 0.38931, -0.32471, 0.79827),
		"LeftForeArm": Quaternion(0.10939, 0.19028, -0.55787, 0.80038),
		"LeftHand": Quaternion(-0.06199, -0.30402, 0.16122, 0.93688)
	},
	"pocket_t_l": {
		"LeftShoulder": Quaternion(-0.54395, -0.43186, -0.49924, 0.51805),
		"LeftArm": Quaternion(-0.46601, 0.37414, -0.35113, 0.72081),
		"LeftForeArm": Quaternion(0.04994, 0.15582, -0.21822, 0.96208),
		"LeftHand": Quaternion(-0.02221, -0.27232, 0.02078, 0.96172)
	},
	"adjust_hair_l": {
		"LeftShoulder": Quaternion(-0.51304, -0.45994, -0.44524, 0.57184),
		"LeftArm": Quaternion(0.28022, 0.07358, -0.52079, 0.80302),
		"LeftForeArm": Quaternion(0.77597, 0.07131, 0.09591, 0.61934),
		"LeftHand": Quaternion(-0.28766, -0.15953, -0.10363, 0.93865)
	},
	"adjust_hair_l2": {
		"LeftShoulder": Quaternion(-0.51166, -0.46261, -0.45206, 0.56554),
		"LeftArm": Quaternion(0.31857, 0.09684, -0.47317, 0.81563),
		"LeftForeArm": Quaternion(0.76106, 0.05750, 0.18210, 0.61993),
		"LeftHand": Quaternion(-0.29728, -0.15688, -0.10464, 0.93598)
	},
	"adjust_strap_l": {
		"LeftShoulder": Quaternion(-0.51633, -0.45836, -0.45634, 0.56130),
		"LeftArm": Quaternion(-0.13406, 0.27566, -0.44920, 0.83920),
		"LeftForeArm": Quaternion(0.40364, 0.18604, -0.70955, 0.54681),
		"LeftHand": Quaternion(0.59416, -0.28011, -0.42822, 0.62060)
	},
	"adjust_strap_l2": {
		"LeftShoulder": Quaternion(-0.52288, -0.45174, -0.45821, 0.55908),
		"LeftArm": Quaternion(-0.13402, 0.27569, -0.44914, 0.83923),
		"LeftForeArm": Quaternion(0.34868, 0.18986, -0.71488, 0.57561),
		"LeftHand": Quaternion(0.59070, -0.27148, -0.48953, 0.58114)
	},
	"rub_l_a": {
		"LeftShoulder": Quaternion(-0.54549, -0.42679, -0.44940, 0.56421),
		"LeftArm": Quaternion(-0.33663, 0.17280, -0.59991, 0.70493),
		"LeftForeArm": Quaternion(0.04083, 0.18584, -0.49986, 0.84495),
		"LeftHand": Quaternion(0.16798, -0.53032, -0.24731, 0.79333)
	},
	"rub_l_b": {
		"LeftShoulder": Quaternion(-0.54782, -0.42469, -0.45140, 0.56193),
		"LeftArm": Quaternion(-0.35560, 0.16178, -0.61180, 0.68780),
		"LeftForeArm": Quaternion(0.01070, 0.18078, -0.44498, 0.87704),
		"LeftHand": Quaternion(0.11034, -0.59809, -0.21652, 0.76369)
	},
	"stretch_l": {
		"LeftShoulder": Quaternion(-0.45944, -0.52155, -0.50072, 0.51592),
		"LeftArm": Quaternion(-0.15562, 0.41978, -0.24189, 0.86084),
		"LeftForeArm": Quaternion(-0.08001, 0.19333, -0.63656, 0.74230),
		"LeftHand": Quaternion(0.14376, -0.24044, 0.25862, 0.92447)
	},
	"mid_l": {
		"LeftShoulder": Quaternion(-0.53011, -0.44541, -0.46897, 0.54833),
		"LeftArm": Quaternion(-0.18634, 0.41349, -0.26086, 0.85221),
		"LeftForeArm": Quaternion(0.32237, 0.18974, -0.64321, 0.66810),
		"LeftHand": Quaternion(-0.05346, -0.20177, 0.27050, 0.93982)
	},
}

const RIGHT_ARMS: Dictionary = {
	"rest_r": {
		"RightShoulder": Quaternion(-0.53490, 0.44125, 0.49617, 0.52249),
		"RightArm": Quaternion(-0.46474, -0.48694, 0.18146, 0.71693),
		"RightForeArm": Quaternion(0.23129, -0.15354, 0.46153, 0.84257),
		"RightHand": Quaternion(-0.08137, 0.20440, -0.18500, 0.95780)
	},
	"rest_r_b": {
		"RightShoulder": Quaternion(-0.53764, 0.43831, 0.48555, 0.53204),
		"RightArm": Quaternion(-0.46858, -0.47087, 0.21126, 0.71700),
		"RightForeArm": Quaternion(0.24129, -0.15325, 0.46313, 0.83893),
		"RightHand": Quaternion(-0.07127, 0.20591, -0.19353, 0.95659)
	},
	"pocket_j_r": {
		"RightShoulder": Quaternion(-0.55743, 0.41682, 0.47342, 0.53982),
		"RightArm": Quaternion(-0.32488, -0.39739, 0.33157, 0.79158),
		"RightForeArm": Quaternion(0.11044, -0.16976, 0.58228, 0.78736),
		"RightHand": Quaternion(-0.05719, 0.30394, -0.19562, 0.93063)
	},
	"pocket_t_r": {
		"RightShoulder": Quaternion(-0.54545, 0.42996, 0.49743, 0.51979),
		"RightArm": Quaternion(-0.45279, -0.40034, 0.33091, 0.72471),
		"RightForeArm": Quaternion(0.07050, -0.14034, 0.30043, 0.94078),
		"RightHand": Quaternion(-0.02390, 0.27314, -0.07451, 0.95879)
	},
	"scratch_r_a": {
		"RightShoulder": Quaternion(-0.50949, 0.46556, 0.45475, 0.56291),
		"RightArm": Quaternion(0.37254, -0.22671, 0.28488, 0.85362),
		"RightForeArm": Quaternion(0.84435, 0.02766, -0.33214, 0.41951),
		"RightHand": Quaternion(-0.50556, 0.10105, 0.12825, 0.84720)
	},
	"scratch_r_b": {
		"RightShoulder": Quaternion(-0.51560, 0.45869, 0.45224, 0.56501),
		"RightArm": Quaternion(0.35573, -0.21816, 0.30994, 0.85428),
		"RightForeArm": Quaternion(0.84024, 0.01854, -0.29686, 0.45334),
		"RightHand": Quaternion(-0.47674, 0.11033, 0.07333, 0.86901)
	},
	"adjust_strap_r": {
		"RightShoulder": Quaternion(-0.51792, 0.45656, 0.45438, 0.56289),
		"RightArm": Quaternion(-0.13808, -0.27119, 0.47504, 0.82567),
		"RightForeArm": Quaternion(0.37165, -0.16511, 0.73167, 0.54706),
		"RightHand": Quaternion(0.54365, 0.28053, 0.46228, 0.64191)
	},
	"adjust_strap_r2": {
		"RightShoulder": Quaternion(-0.52445, 0.44992, 0.45626, 0.56067),
		"RightArm": Quaternion(-0.13820, -0.27294, 0.47283, 0.82634),
		"RightForeArm": Quaternion(0.32108, -0.16910, 0.73371, 0.57444),
		"RightHand": Quaternion(0.54046, 0.27252, 0.51999, 0.60270)
	},
	"adjust_jkt_r_a": {
		"RightShoulder": Quaternion(-0.54781, 0.42533, 0.45643, 0.55737),
		"RightArm": Quaternion(-0.29962, -0.19995, 0.58630, 0.72560),
		"RightForeArm": Quaternion(-0.09999, -0.16396, 0.47933, 0.85637),
		"RightHand": Quaternion(-0.32043, 0.35921, 0.02200, 0.87625)
	},
	"adjust_jkt_r_b": {
		"RightShoulder": Quaternion(-0.54624, 0.42780, 0.46342, 0.55123),
		"RightArm": Quaternion(-0.34233, -0.19617, 0.59291, 0.70199),
		"RightForeArm": Quaternion(-0.11230, -0.14943, 0.34971, 0.91802),
		"RightHand": Quaternion(-0.33891, 0.31306, 0.01225, 0.88712)
	},
	"rub_r_a": {
		"RightShoulder": Quaternion(-0.54697, 0.42489, 0.44743, 0.56577),
		"RightArm": Quaternion(-0.33701, -0.18329, 0.60627, 0.69661),
		"RightForeArm": Quaternion(0.03104, -0.16524, 0.51057, 0.84323),
		"RightHand": Quaternion(0.16691, 0.53452, 0.24562, 0.79127)
	},
	"rub_r_b": {
		"RightShoulder": Quaternion(-0.54697, 0.42489, 0.44743, 0.56577),
		"RightArm": Quaternion(-0.32784, -0.18533, 0.60374, 0.70262),
		"RightForeArm": Quaternion(0.04937, -0.16796, 0.54315, 0.82118),
		"RightHand": Quaternion(0.15508, 0.60078, 0.27281, 0.73524)
	},
	"stretch_r": {
		"RightShoulder": Quaternion(-0.46126, 0.51995, 0.49892, 0.51766),
		"RightArm": Quaternion(-0.15767, -0.42583, 0.25178, 0.85464),
		"RightForeArm": Quaternion(-0.07961, -0.17962, 0.65949, 0.72558),
		"RightHand": Quaternion(0.15026, 0.23815, -0.29303, 0.91369)
	},
	"mid_r": {
		"RightShoulder": Quaternion(-0.53166, 0.44356, 0.46706, 0.54996),
		"RightArm": Quaternion(-0.19020, -0.41583, 0.27759, 0.84490),
		"RightForeArm": Quaternion(0.31148, -0.16648, 0.66455, 0.65851),
		"RightHand": Quaternion(-0.04797, 0.20050, -0.30569, 0.92954)
	},
}

