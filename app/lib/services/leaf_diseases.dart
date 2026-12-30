/// The plants and diseases of the trained Leaf Doctor.
///
/// DRAFT: the steps are general plant care, written without product names or amounts.
/// An agriculture officer must check them before real farmers use them.
library;

/// Name in `labels.txt` -> name in the app. Only plants that passed the test (ml/leaf/REPORT.md).
/// Left out: rice, cucumber and grapes (too many mistakes), coffee (no healthy photos), tea (only healthy photos).
const leafPlants = {
  'potato': 'Potato',
  'tomato': 'Tomato',
  'maize': 'Maize',
  'bell_pepper': 'Bell pepper',
  'cassava': 'Cassava',
  'mango': 'Mango',
  'strawberry': 'Strawberry',
  'black_pepper': 'Black pepper',
  'sugarcane': 'Sugarcane',
  'cashew': 'Cashew',
};

class LeafDisease {
  const LeafDisease(this.name, this.sign, this.steps, {this.fungal = false});
  final String name, sign;
  final List<String> steps;

  /// Spreads in humid air: shows the "High fungal risk" card. Late blight is a water mould, but it is managed the same way.
  final bool fungal;
}

const healthyLeaf = 'Healthy leaf';

/// For a disease without its own steps.
const generalSteps = ['Remove infected leaves and keep them away from the field.', 'Avoid overhead watering. Keep leaves dry.', 'Apply a recommended fungicide as advised by your agriculture officer.'];

const _officer = 'Ask your agriculture officer before you spray.';
const _virus = ['Pull out sick plants so it does not spread.', 'Control small insects such as aphids and whiteflies. Ask your agriculture officer how.', 'Use healthy, certified seed or plants next time.'];
const _insects = ['Look under the leaves for insects and eggs.', 'Remove badly damaged leaves.', _officer];
const _mites = ['Look under the leaves for very small mites and fine webs.', 'Remove the worst leaves. Do not let the plants get too dry.', _officer];
const _bacteria = ['Remove infected leaves and keep them away from the field.', 'Do not work with wet plants. Clean your tools after use.', 'A fungicide does not cure bacteria. Ask your agriculture officer what to use.'];
const _wilt = ['Pull out sick plants with their roots and take them out of the field.', 'Do not move soil or water from sick plants to healthy ones.', 'Plant a crop from another family here next season.'];
const _tree = ['Cut off infected leaves and twigs and take them away.', 'Open the tree so that light and air come in.', 'Ask your agriculture officer about a suitable fungicide.'];
const _cane = ['Remove and destroy sick plants with their roots.', 'Plant healthy, certified setts next time.', 'Ask your agriculture officer about a resistant variety.'];
const _maize = ['Watch how fast the spots move to the upper leaves.', 'Clear old maize leaves after harvest and plant another crop next season.', 'Ask your agriculture officer about a fungicide or a resistant variety.'];

/// Name in `labels.txt` without the healthy ones.
const leafDiseases = {
  'potato__early_blight': LeafDisease('Potato Early Blight', 'Spots have dark rings', generalSteps, fungal: true),
  'potato__late_blight': LeafDisease('Potato Late Blight', 'Brown marks near leaf edge', generalSteps, fungal: true),
  'potato__fungi': LeafDisease('Potato Fungal Disease', 'Spots or mould on the leaf', generalSteps, fungal: true),
  'potato__pest': LeafDisease('Potato Pest Damage', 'Holes or bite marks', _insects),
  'potato__virus': LeafDisease('Potato Virus Disease', 'Curled or patchy yellow leaf', _virus),
  'tomato__bacterial_spot': LeafDisease('Tomato Bacterial Spot', 'Small dark, wet-looking spots', _bacteria),
  'tomato__early_blight': LeafDisease('Tomato Early Blight', 'Spots have dark rings', generalSteps, fungal: true),
  'tomato__late_blight': LeafDisease('Tomato Late Blight', 'Large brown, wet-looking marks', generalSteps, fungal: true),
  'tomato__leaf_mold': LeafDisease('Tomato Leaf Mold', 'Yellow spots, mould under the leaf', ['Remove infected leaves and keep them away from the field.', 'Give plants more air. Open the sides of a plant house.', 'Ask your agriculture officer about a suitable fungicide.'], fungal: true),
  'tomato__mosaic_virus': LeafDisease('Tomato Mosaic Virus', 'Light and dark green pattern', ['Pull out sick plants so it does not spread.', 'Wash your hands and tools. This virus spreads by touch.', 'Use healthy, certified seed next time.']),
  'tomato__septoria_leaf_spot': LeafDisease('Tomato Septoria Leaf Spot', 'Many small spots, grey in the middle', generalSteps, fungal: true),
  'tomato__spider_mites': LeafDisease('Tomato Spider Mites', 'Tiny yellow dots, fine webs', _mites),
  'tomato__target_spot': LeafDisease('Tomato Target Spot', 'Brown spots with light rings', generalSteps, fungal: true),
  'tomato__verticillium_wilt': LeafDisease('Tomato Verticillium Wilt', 'Yellow, V-shaped leaf edges', _wilt, fungal: true),
  'tomato__yellow_leaf_curl_virus': LeafDisease('Tomato Yellow Leaf Curl Virus', 'Small, yellow leaves that curl up', _virus),
  'maize__common_rust': LeafDisease('Maize Common Rust', 'Small red-brown bumps', _maize, fungal: true),
  'maize__gray_leaf_spot': LeafDisease('Maize Gray Leaf Spot', 'Long grey, box-shaped spots', _maize, fungal: true),
  'maize__lethal_necrosis': LeafDisease('Maize Lethal Necrosis', 'Yellow leaf that dries from the edge', _virus),
  'maize__northern_leaf_blight': LeafDisease('Maize Northern Leaf Blight', 'Long, grey-brown marks', _maize, fungal: true),
  'maize__streak_virus': LeafDisease('Maize Streak Virus', 'Thin yellow lines along the leaf', _virus),
  'bell_pepper__bacterial_spot': LeafDisease('Bell Pepper Bacterial Spot', 'Small dark, wet-looking spots', _bacteria),
  'cassava__bacterial_blight': LeafDisease('Cassava Bacterial Blight', 'Wet-looking, angled spots', ['Remove and destroy sick plants.', 'Clean your knife after each plant.', 'Take stem cuttings only from healthy plants.']),
  'cassava__brown_spot': LeafDisease('Cassava Brown Spot', 'Round brown spots', ['Remove badly infected leaves.', 'Give plants more space for airflow.', 'Take stem cuttings only from healthy plants.'], fungal: true),
  'cassava__green_mite': LeafDisease('Cassava Green Mite', 'Small yellow dots on young leaves', _mites),
  'cassava__mosaic': LeafDisease('Cassava Mosaic', 'Twisted leaf with yellow patches', ['Pull out sick plants so it does not spread.', 'Take stem cuttings only from healthy plants.', 'Ask your agriculture officer how to control whiteflies.']),
  'mango__anthracnose': LeafDisease('Mango Anthracnose', 'Dark spots that join together', _tree, fungal: true),
  'mango__bacterial_canker': LeafDisease('Mango Bacterial Canker', 'Raised dark spots, yellow around them', ['Cut off infected twigs and take them away.', 'Clean your tools after each tree.', 'A fungicide does not cure bacteria. Ask your agriculture officer what to use.']),
  'mango__cutting_weevil': LeafDisease('Mango Cutting Weevil', 'Young leaves cut straight across', ['Collect the cut leaves on the ground and destroy them. The eggs are inside.', 'Check new leaves each week.', _officer]),
  'mango__die_back': LeafDisease('Mango Die Back', 'Twigs dry from the tip', ['Cut dry twigs a little below the dead part and take them away.', 'Clean your tools after each tree.', 'Ask your agriculture officer about a suitable fungicide.'], fungal: true),
  'mango__gall_midge': LeafDisease('Mango Gall Midge', 'Small bumps on the leaf', ['Remove leaves with bumps and destroy them.', 'Clear weeds and fallen leaves under the tree.', _officer]),
  'mango__powdery_mildew': LeafDisease('Mango Powdery Mildew', 'White powder on the leaf', _tree, fungal: true),
  'mango__sooty_mould': LeafDisease('Mango Sooty Mould', 'Black layer on the leaf', ['Look for small insects that leave sticky juice. The mould grows on it.', 'Control the insects first. Ask your agriculture officer how.', 'Cut some branches so that light and air come in.'], fungal: true),
  'strawberry__leaf_scorch': LeafDisease('Strawberry Leaf Scorch', 'Purple spots, dry leaf edges', generalSteps, fungal: true),
  'black_pepper__leaf_blight': LeafDisease('Black Pepper Leaf Blight', 'Dark brown marks on the leaf', ['Remove infected leaves and vines and take them away.', 'Do not let water stand around the roots.', 'Ask your agriculture officer about a suitable fungicide.'], fungal: true),
  'black_pepper__yellow_mottle_virus': LeafDisease('Black Pepper Yellow Mottle Virus', 'Small leaf with yellow patches', _virus),
  'sugarcane__banded_chlorosis': LeafDisease('Sugarcane Banded Chlorosis', 'Pale bands across the leaf', ['Cold or heat often causes this. New leaves can grow well again.', 'Water in time and feed the plants as advised.', 'If new leaves also have bands, ask your agriculture officer.']),
  'sugarcane__brown_rust': LeafDisease('Sugarcane Brown Rust', 'Small red-brown bumps', _cane, fungal: true),
  'sugarcane__brown_spot': LeafDisease('Sugarcane Brown Spot', 'Red-brown spots, yellow around them', ['Remove badly infected leaves.', 'Do not let water stand in the field.', 'Ask your agriculture officer about a suitable fungicide.'], fungal: true),
  'sugarcane__grassy_shoot': LeafDisease('Sugarcane Grassy Shoot', 'Many thin, pale shoots', _cane),
  'sugarcane__pokkah_boeng': LeafDisease('Sugarcane Pokkah Boeng', 'Twisted, pale young leaves', _cane, fungal: true),
  'sugarcane__sett_rot': LeafDisease('Sugarcane Sett Rot', 'Weak shoots, red inside the sett', ['Remove rotten setts and dry plants.', 'Do not let water stand in the field.', 'Plant healthy setts. Ask your agriculture officer how to treat them.'], fungal: true),
  'sugarcane__smut': LeafDisease('Sugarcane Smut', 'Black whip from the top of the plant', ['Cover the black whip with a bag, then cut it. The powder spreads the disease.', 'Pull out the sick plant and destroy it.', 'Plant healthy setts of a resistant variety next time.'], fungal: true),
  'sugarcane__viral_disease': LeafDisease('Sugarcane Virus Disease', 'Light and dark green pattern', _cane),
  'sugarcane__yellow_leaf': LeafDisease('Sugarcane Yellow Leaf', 'Yellow line in the middle of the leaf', _cane),
  'cashew__anthracnose': LeafDisease('Cashew Anthracnose', 'Red-brown, dry marks', _tree, fungal: true),
  'cashew__leaf_miner': LeafDisease('Cashew Leaf Miner', 'Pale, winding lines in the leaf', _insects),
  'cashew__red_rust': LeafDisease('Cashew Red Rust', 'Orange-brown, soft spots', ['Cut off infected leaves and twigs.', 'Open the tree so that light and air come in.', 'Ask your agriculture officer what to use.']),
};

/// Older names, from the demo and the expert answers.
const _other = {
  'Bacterial Wilt': LeafDisease('Bacterial Wilt', '', ['Pull out sick plants with their roots and take them out of the field.', 'Do not let water run from sick plants to healthy ones.', 'There is no spray that cures it. Do not plant potato, tomato, chilli or brinjal here next season.']),
  'Leaf spot': LeafDisease('Leaf spot', 'Small round brown spots', generalSteps, fungal: true),
};

final _byName = {for (final d in leafDiseases.values) d.name: d, ..._other};
LeafDisease? diseaseNamed(String name) => _byName[name];

/// The plant of a saved result, from its disease names. The demo has only potato.
String plantOf(List<String> names) => leafPlants.values.firstWhere((p) => names.any((n) => n.toLowerCase().startsWith('${p.toLowerCase()} ')), orElse: () => 'Potato');
