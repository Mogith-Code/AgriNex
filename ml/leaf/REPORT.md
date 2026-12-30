# Leaf Doctor

Trained on 29 December 2026. Datasets: LeafNet, DOI 10.21227/epxf-hr31, and Potato Disease Classification, DOI 10.21227/n3ce-a694.

Model: MobileNetV3 Large, float16. Photos: 41832 for training, 8968 for checking, 8981 for the test.

| Exported phone model, unseen photos | |
|---|---|
| Accuracy, plant chosen first | 0.928 |
| F1 (macro) | 0.928 |
| Accuracy without choosing the plant | 0.925 |
| Accuracy before export | 0.929 |
| Photos with a sure answer (60% or more) | 0.941 |
| Right, when sure | 0.954 |

## Each plant

| Plant | Test photos | Accuracy | F1 | Sure answers | Right, when sure |
|---|---|---|---|---|---|
| bell_pepper | 300 | 1.000 | 1.000 | 0.987 | 1.000 |
| black_pepper | 123 | 1.000 | 1.000 | 1.000 | 1.000 |
| cashew | 600 | 0.953 | 0.953 | 0.972 | 0.961 |
| cassava | 750 | 0.937 | 0.937 | 0.972 | 0.945 |
| coffee | 453 | 1.000 | 1.000 | 1.000 | 1.000 |
| cucumber | 120 | 0.858 | 0.854 | 0.925 | 0.901 |
| grapes | 800 | 0.865 | 0.797 | 0.861 | 0.933 |
| maize | 900 | 0.920 | 0.920 | 0.958 | 0.933 |
| mango | 597 | 1.000 | 1.000 | 1.000 | 1.000 |
| potato | 861 | 0.933 | 0.929 | 0.964 | 0.945 |
| rice | 852 | 0.844 | 0.888 | 0.839 | 0.908 |
| strawberry | 247 | 1.000 | 1.000 | 0.984 | 1.000 |
| sugarcane | 757 | 0.978 | 0.978 | 0.987 | 0.985 |
| tomato | 1531 | 0.897 | 0.897 | 0.904 | 0.942 |

## Each class

| Class | Test photos | F1 | Most often mixed with |
|---|---|---|---|
| bell_pepper__bacterial_spot | 150 | 1.000 |  |
| bell_pepper__healthy | 150 | 1.000 |  |
| black_pepper__healthy | 41 | 1.000 |  |
| black_pepper__leaf_blight | 41 | 1.000 |  |
| black_pepper__yellow_mottle_virus | 41 | 1.000 |  |
| cashew__anthracnose | 150 | 0.913 | cashew__leaf_miner |
| cashew__healthy | 150 | 0.970 | cashew__anthracnose |
| cashew__leaf_miner | 150 | 0.946 | cashew__anthracnose |
| cashew__red_rust | 150 | 0.983 | cashew__anthracnose |
| cassava__bacterial_blight | 150 | 0.892 | cassava__brown_spot |
| cassava__brown_spot | 150 | 0.902 | cassava__bacterial_blight |
| cassava__green_mite | 150 | 0.963 | cassava__mosaic |
| cassava__healthy | 150 | 0.970 | cassava__bacterial_blight |
| cassava__mosaic | 150 | 0.959 | cassava__green_mite |
| coffee__cercospora | 49 | 1.000 |  |
| coffee__leaf_miner | 150 | 1.000 |  |
| coffee__leaf_rust | 150 | 1.000 |  |
| coffee__phoma | 104 | 1.000 |  |
| cucumber__anthracnose | 24 | 0.732 | cucumber__downy_mildew |
| cucumber__bacterial_wilt | 24 | 0.939 | cucumber__gummy_stem_blight |
| cucumber__downy_mildew | 24 | 0.809 | cucumber__gummy_stem_blight |
| cucumber__gummy_stem_blight | 24 | 0.852 | cucumber__anthracnose |
| cucumber__healthy | 24 | 0.939 | cucumber__anthracnose |
| grapes__black_rot | 150 | 0.814 | grapes__downy_mildew |
| grapes__brown_spot | 115 | 0.837 | grapes__mites |
| grapes__downy_mildew | 49 | 0.500 | grapes__healthy |
| grapes__esca | 150 | 0.997 |  |
| grapes__healthy | 150 | 0.899 | grapes__downy_mildew |
| grapes__leaf_blight | 150 | 1.000 |  |
| grapes__mites | 36 | 0.535 | grapes__brown_spot |
| maize__common_rust | 150 | 0.990 | maize__gray_leaf_spot |
| maize__gray_leaf_spot | 150 | 0.808 | maize__northern_leaf_blight |
| maize__healthy | 150 | 0.976 | maize__gray_leaf_spot |
| maize__lethal_necrosis | 150 | 0.974 | maize__gray_leaf_spot |
| maize__northern_leaf_blight | 150 | 0.817 | maize__gray_leaf_spot |
| maize__streak_virus | 150 | 0.957 | maize__lethal_necrosis |
| mango__anthracnose | 73 | 1.000 |  |
| mango__bacterial_canker | 75 | 1.000 |  |
| mango__cutting_weevil | 75 | 1.000 |  |
| mango__die_back | 74 | 1.000 |  |
| mango__gall_midge | 75 | 1.000 |  |
| mango__healthy | 75 | 1.000 |  |
| mango__powdery_mildew | 75 | 1.000 |  |
| mango__sooty_mould | 75 | 1.000 |  |
| potato__early_blight | 150 | 0.977 | potato__late_blight |
| potato__fungi | 112 | 0.839 | potato__pest |
| potato__healthy | 150 | 0.987 | potato__virus |
| potato__late_blight | 150 | 0.973 | potato__early_blight |
| potato__pest | 149 | 0.860 | potato__fungi |
| potato__virus | 150 | 0.936 | potato__fungi |
| rice__bacterial_blight | 105 | 0.995 |  |
| rice__brown_spot | 150 | 0.859 | rice__healthy |
| rice__healthy | 150 | 0.764 | rice__hispa |
| rice__hispa | 150 | 0.747 | rice__healthy |
| rice__leaf_blast | 150 | 0.755 | rice__hispa |
| rice__leaf_scald | 48 | 1.000 |  |
| rice__leaf_smut | 48 | 1.000 |  |
| rice__narrow_brown_spot | 51 | 0.981 |  |
| strawberry__healthy | 97 | 1.000 |  |
| strawberry__leaf_scorch | 150 | 1.000 |  |
| sugarcane__banded_chlorosis | 63 | 0.968 | sugarcane__brown_rust |
| sugarcane__brown_rust | 33 | 0.914 | sugarcane__brown_spot |
| sugarcane__brown_spot | 150 | 0.959 | sugarcane__brown_rust |
| sugarcane__grassy_shoot | 52 | 0.990 |  |
| sugarcane__healthy | 65 | 0.992 |  |
| sugarcane__pokkah_boeng | 45 | 1.000 |  |
| sugarcane__sett_rot | 98 | 1.000 |  |
| sugarcane__smut | 31 | 1.000 |  |
| sugarcane__viral_disease | 84 | 0.971 | sugarcane__healthy |
| sugarcane__yellow_leaf | 136 | 0.982 | sugarcane__grassy_shoot |
| tomato__bacterial_spot | 150 | 0.938 | tomato__septoria_leaf_spot |
| tomato__early_blight | 150 | 0.784 | tomato__verticillium_wilt |
| tomato__healthy | 150 | 0.955 | tomato__mosaic_virus |
| tomato__late_blight | 150 | 0.956 | tomato__healthy |
| tomato__leaf_mold | 150 | 0.944 | tomato__septoria_leaf_spot |
| tomato__mosaic_virus | 65 | 0.940 | tomato__healthy |
| tomato__septoria_leaf_spot | 150 | 0.748 | tomato__verticillium_wilt |
| tomato__spider_mites | 150 | 0.970 | tomato__target_spot |
| tomato__target_spot | 150 | 0.948 | tomato__healthy |
| tomato__verticillium_wilt | 116 | 0.754 | tomato__early_blight |
| tomato__yellow_leaf_curl_virus | 150 | 0.931 | tomato__verticillium_wilt |

## Limits

- tea has only one class with enough photos. The app must not offer it.
- coffee has no healthy class, so every leaf would be called ill. The app must not offer it.
- Exact copies were removed, but photos of the same leaf can still be in training and in the test. Real field photos can give lower numbers.
- Many photos have a plain background. Test with real photos from Sri Lankan fields.
- The model always chooses one of its classes, also for a photo that is not a leaf.
