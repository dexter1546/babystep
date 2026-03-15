# YAMNet TFLite Model

Place the YAMNet TFLite model here as `yamnet.tflite`.

## Download

1. Go to: https://www.kaggle.com/models/google/yamnet/tfLite/classification-tflite/1
2. Download the `.tflite` file
3. Rename it to `yamnet.tflite`
4. Place it in this folder: `assets/models/yamnet.tflite`

## Model details

- Input:  float32 waveform, shape [15600] — 16 kHz mono, ~0.975 s
- Output: float32 scores, shape [521] — 521 AudioSet classes
- Class 22 = "Baby cry, infant cry"
- Class 21 = "Crying, sobbing"
