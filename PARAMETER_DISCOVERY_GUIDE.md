# DeepAR Parameter Discovery Guide

This guide helps you find the correct `gameObject`, `component`, and `parameter` names for different DeepAR effects.

## Understanding DeepAR Effect Structure

DeepAR effects are hierarchical structures with:
- **GameObject**: The root node or specific object in the effect
- **Component**: A specific component attached to the GameObject (can be empty)
- **Parameter**: The specific property you want to modify

## Common Parameter Patterns

### Beauty Filters
```dart
// Common beauty filter parameters
gameObject: "Beauty"          // or "BeautyFilter", "beauty"
component: ""                 // often empty for direct node parameters
parameter: "intensity"        // or "strength", "amount"

// Alternative patterns:
gameObject: "filters", component: "Beauty", parameter: "intensity"
gameObject: "effect", component: "BeautyComponent", parameter: "value"
```

### Skin Smoothness
```dart
// Common smoothness parameters
gameObject: "SkinSmooth"      // or "Smoothness", "smooth"
component: ""                 // or "SmoothComponent"
parameter: "intensity"        // or "smoothness", "strength"

// Alternative patterns:
gameObject: "filters", component: "Smooth", parameter: "value"
gameObject: "skin", component: "SmoothFilter", parameter: "amount"
```

### Brightness/Exposure
```dart
// Common brightness parameters
gameObject: "Brightness"      // or "brightness", "Exposure"
component: ""                 // often empty
parameter: "intensity"        // or "value", "brightness", "exposure"

// Alternative patterns:
gameObject: "filters", component: "Brightness", parameter: "value"
gameObject: "effect", component: "BrightnessFilter", parameter: "strength"
gameObject: "root", component: "", parameter: "brightness"
```

### Eye Enhancement
```dart
// Common eye enhancement parameters
gameObject: "EyeEnhancer"     // or "Eyes", "EyeFilter"
component: ""                 // or "EyeComponent"
parameter: "enhance"          // or "intensity", "enabled"

// Alternative patterns:
gameObject: "filters", component: "Eyes", parameter: "enhancement"
gameObject: "face", component: "EyeEnhancement", parameter: "value"
```

## Parameter Discovery Methods

### Method 1: Effect Documentation
Check the effect documentation or DeepAR Studio for parameter names.

### Method 2: Common Naming Conventions
Try these common patterns:

**GameObject Names:**
- Effect-specific: `Beauty`, `Smoothness`, `Brightness`, `Eyes`
- Generic: `filters`, `effect`, `root`, `face`, `skin`
- Lowercase variants: `beauty`, `smoothness`, `brightness`

**Component Names:**
- Often empty: `""`
- Descriptive: `BeautyComponent`, `SmoothComponent`, `BrightnessFilter`
- Simple: `Beauty`, `Smooth`, `Brightness`

**Parameter Names:**
- `intensity` (most common)
- `value`
- `strength`
- `amount`
- `enabled` (for boolean parameters)
- Effect-specific: `brightness`, `smoothness`, `enhancement`

### Method 3: Systematic Testing
Use the fallback system to test multiple combinations:

```dart
await _controller.changeParameterFloat(
  gameObject: "Brightness",
  intensity: 0.7,
  fallbackCombinations: [
    {'gameObject': 'brightness', 'component': '', 'parameter': 'intensity'},
    {'gameObject': 'filters', 'component': 'Brightness', 'parameter': 'value'},
    {'gameObject': 'effect', 'component': 'BrightnessFilter', 'parameter': 'strength'},
    {'gameObject': 'root', 'component': '', 'parameter': 'brightness'},
    {'gameObject': 'Exposure', 'component': '', 'parameter': 'intensity'},
  ],
);
```

## Effect-Specific Parameter Maps

### Standard Beauty Effect
```dart
final beautyParameters = {
  'beauty_intensity': {
    'gameObject': 'Beauty',
    'component': '',
    'parameter': 'intensity',
    'fallbacks': [
      {'gameObject': 'beauty', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'filters', 'component': 'Beauty', 'parameter': 'value'},
    ]
  },
  'skin_smoothness': {
    'gameObject': 'SkinSmooth',
    'component': '',
    'parameter': 'intensity',
    'fallbacks': [
      {'gameObject': 'Smoothness', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'filters', 'component': 'Smooth', 'parameter': 'value'},
    ]
  },
  'brightness': {
    'gameObject': 'Brightness',
    'component': '',
    'parameter': 'intensity',
    'fallbacks': [
      {'gameObject': 'brightness', 'component': '', 'parameter': 'intensity'},
      {'gameObject': 'filters', 'component': 'Brightness', 'parameter': 'value'},
      {'gameObject': 'Exposure', 'component': '', 'parameter': 'intensity'},
    ]
  }
};
```

## Testing Your Parameters

### 1. Enable Logging
Make sure logging is enabled to see which parameter combinations work:

```dart
import 'dart:developer';

// The controller will log successful and failed attempts
```

### 2. Test with Small Values
Start with small parameter changes to see if they take effect:

```dart
// Test with a small change first
await _controller.changeParameterFloat(
  gameObject: "Brightness",
  intensity: 0.1, // Small change to see if it works
);
```

### 3. Use the Fallback System
Always provide fallback combinations for robust parameter changes:

```dart
await _controller.changeParameterFloat(
  gameObject: "Brightness",
  intensity: value,
  fallbackCombinations: [
    {'gameObject': 'brightness', 'component': '', 'parameter': 'value'},
    {'gameObject': 'filters', 'component': 'Brightness', 'parameter': 'intensity'},
    {'gameObject': 'effect', 'component': 'BrightnessFilter', 'parameter': 'strength'},
  ],
);
```

## Debugging Tips

### 1. Check Logs
Monitor the console for parameter change attempts:
```
Parameter changed successfully: Brightness..intensity = 0.7
Primary parameter combination failed: filters.Brightness.value - Exception
Fallback 1 failed: brightness..intensity - Exception
Parameter changed with fallback 2: effect.BrightnessFilter.strength = 0.7
```

### 2. Test with Known Working Effects
Start with effects you know work, then apply the same parameter patterns to new effects.

### 3. Use DeepAR Studio
If you have access to DeepAR Studio, check the effect hierarchy and parameter names there.

## Common Issues and Solutions

### Issue: Parameter Not Found
**Solution**: Try different gameObject names (capitalization matters)

### Issue: No Visual Change
**Solution**: 
- Check if the parameter value range is correct (0.0-1.0 vs 0-100)
- Try different parameter names (`intensity` vs `value` vs `strength`)

### Issue: Effect Crashes
**Solution**: 
- Ensure the effect is loaded before changing parameters
- Use try-catch blocks around parameter changes

## Best Practices

1. **Always use fallback combinations** for robust parameter changes
2. **Log parameter attempts** to understand what works
3. **Test incrementally** with small parameter changes first
4. **Document working combinations** for future use
5. **Use consistent naming** across your application

## Example Implementation

See `filter_intensity_example.dart` for a complete implementation using these patterns with fallback combinations and proper error handling.
