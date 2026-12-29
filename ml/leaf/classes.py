"""Which photo folders Leaf Doctor learns from, and their label: <plant>__<disease>.

Left out: plants with only one class (nothing to compare), plants not grown much in Sri Lanka,
and the Mobile Camera Denoising dataset (its 4,000 photos come from 6-11 real photos per disease).
"""
POTATO = {"Early Blight": "early_blight", "Late Blight": "late_blight", "Healthy": "healthy", "Fungi": "fungi", "Pest": "pest", "Virus": "virus"}
LEAFNET = {
    "potato": {"Potato___Early_blight": "early_blight", "Potato___Late_blight": "late_blight", "Potato___healthy": "healthy"},
    "tomato": {
        "Tomato verticulium wilt": "verticillium_wilt", "Tomato___Bacterial_spot": "bacterial_spot", "Tomato___Early_blight": "early_blight",
        "Tomato___Late_blight": "late_blight", "Tomato___Leaf_Mold": "leaf_mold", "Tomato___Septoria_leaf_spot": "septoria_leaf_spot",
        "Tomato___Spider_mites Two-spotted_spider_mite": "spider_mites", "Tomato___Target_Spot": "target_spot",
        "Tomato___Tomato_Yellow_Leaf_Curl_Virus": "yellow_leaf_curl_virus", "Tomato___Tomato_mosaic_virus": "mosaic_virus", "Tomato___healthy": "healthy"},
    "maize": {
        "Corn Maize MLN": "lethal_necrosis", "Corn Maize MSV": "streak_virus", "Corn_(maize)___Cercospora_leaf_spot Gray_leaf_spot": "gray_leaf_spot",
        "Corn_(maize)___Common_rust_": "common_rust", "Corn_(maize)___Northern_Leaf_Blight": "northern_leaf_blight", "Corn_(maize)___healthy": "healthy"},
    "rice": {
        "Rice  Hispa": "hispa", "Rice  Leaf Blast": "leaf_blast", "Rice BacterialBlight": "bacterial_blight", "Rice Brown Spot": "brown_spot",
        "Rice Healthy": "healthy", "Rice Leaf Scald": "leaf_scald", "Rice Leaf Smut": "leaf_smut", "Rice Narrow Brown Spot": "narrow_brown_spot"},
    "tea": {"Tea Healthy": "healthy", "Tea leaf blight": "leaf_blight", "Tea red leaf spot": "red_leaf_spot", "Tea red scab": "red_scab"},
    "bell_pepper": {"Pepper,_bell___Bacterial_spot": "bacterial_spot", "Pepper,_bell___healthy": "healthy"},
    "black_pepper": {"Pepper black_pepper_healthy": "healthy", "Pepper black_pepper_leaf_blight": "leaf_blight", "Pepper black_pepper_yellow_mottle_virus": "yellow_mottle_virus"},
    "cucumber": {
        "Cucumber  Fresh Leaf": "healthy", "Cucumber Anthracnose": "anthracnose", "Cucumber Bacterial Wilt": "bacterial_wilt",
        "Cucumber Downy Mildew": "downy_mildew", "Cucumber Gummy Stem Blight": "gummy_stem_blight"},
    "cassava": {
        "Cassava bacterial blight": "bacterial_blight", "Cassava brown spot": "brown_spot", "Cassava green mite": "green_mite",
        "Cassava healthy": "healthy", "Cassava mosaic": "mosaic"},
    "sugarcane": {
        "Sugarcane Banded Chlorosis": "banded_chlorosis", "Sugarcane Brown Rust": "brown_rust", "Sugarcane Brown Spot": "brown_spot",
        "Sugarcane Grassy shoot": "grassy_shoot", "Sugarcane Healthy Leaves": "healthy", "Sugarcane Pokkah Boeng": "pokkah_boeng",
        "Sugarcane Sett Rot": "sett_rot", "Sugarcane Smut": "smut", "Sugarcane Viral Disease": "viral_disease", "Sugarcane Yellow Leaf": "yellow_leaf"},
    "mango": {
        "Mango Anthracnose": "anthracnose", "Mango Bacterial Canker": "bacterial_canker", "Mango Cutting Weevil": "cutting_weevil", "Mango Die Back": "die_back",
        "Mango Gall Midge": "gall_midge", "Mango Healthy": "healthy", "Mango Powdery Mildew": "powdery_mildew", "Mango Sooty Mould": "sooty_mould"},
    "grapes": {
        "Grape Brown_Spot": "brown_spot", "Grape Downy_Mildew": "downy_mildew", "Grape Mites_Disease": "mites", "Grape___Black_rot": "black_rot",
        "Grape___Esca_(Black_Measles)": "esca", "Grape___Leaf_blight_(Isariopsis_Leaf_Spot)": "leaf_blight", "Grape___healthy": "healthy"},
    "strawberry": {"Strawberry___Leaf_scorch": "leaf_scorch", "Strawberry___healthy": "healthy"},
    "coffee": {"Coffee  Phoma": "phoma", "Coffee Cerscospora": "cercospora", "Coffee Healthy": "healthy", "Coffee Leaf rust": "leaf_rust", "Coffee Miner": "leaf_miner"},
    "cashew": {"Cashew anthracnose": "anthracnose", "Cashew healthy": "healthy", "Cashew leaf miner": "leaf_miner", "Cashew red rust": "red_rust"},
}
FOLDERS = {
    "potato-disease": {f: f"potato__{d}" for f, d in POTATO.items()},
    "leafnet": {f: f"{plant}__{d}" for plant, folders in LEAFNET.items() for f, d in folders.items()},
}


def plant_of(label):
    return label.split("__")[0]
