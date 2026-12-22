package com.deepar.ai;

import androidx.annotation.NonNull;
import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.SurfaceTexture;
import android.media.Image;
import android.media.MediaScannerConnection;
import android.text.format.DateFormat;
import android.util.Log;
import android.view.Surface;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.nio.ByteBuffer;
import java.util.Date;
import java.util.HashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.regex.PatternSyntaxException;
import java.io.IOException;
import java.io.InputStream;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Matrix;
import android.graphics.RectF;
import java.nio.ByteOrder;
import java.nio.Buffer;

import ai.deepar.ar.ARErrorType;
import ai.deepar.ar.AREventListener;
import ai.deepar.ar.CameraResolutionPreset;
import ai.deepar.ar.DeepARImageFormat;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

import io.flutter.plugin.common.PluginRegistry;
import io.flutter.view.TextureRegistry;
import ai.deepar.ar.DeepAR;

/**
 * DeepArPlugin
 */
public class DeepArPlugin implements FlutterPlugin, AREventListener, ActivityAware, PluginRegistry.RequestPermissionsResultListener {
    /// The MethodChannel that will the communication between Flutter and native Android
    ///
    /// This local reference serves to register the plugin with the Flutter Engine and unregister it
    /// when the Flutter Engine is detached from the Activity
    private MethodChannel cameraXChannel, channel;
    private EventChannel frameEventChannel;
    private EventChannel.EventSink frameEventSink;
    private volatile boolean isFrameCaptureActive = false;

    private final String TAG = "DEEPAR_LOGS";
    private Activity activity;
    private DeepAR deepAR;
    private Surface surface;
    private long textureId;
    private FlutterPluginBinding flutterPlugin;
    private SurfaceTexture tempSurfaceTexture;
    private String videoFilePath;
    private String screenshotPath;

    private CameraResolutionPreset resolutionPreset;

    private enum DeepArResponse {
        videoStarted,
        videoCompleted,
        videoError,
        screenshotTaken
    }


    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {

        onActivityAttached(binding);
    }


    private void onActivityAttached(@NonNull ActivityPluginBinding binding) {
        activity = binding.getActivity();
        setDeepArMethodChannel();
        binding.addRequestPermissionsResultListener(this);
    }

    private void setDeepArMethodChannel() {
        channel = new MethodChannel(flutterPlugin.getBinaryMessenger(), MethodStrings.generalChannel);
        channel.setMethodCallHandler(new MethodCallHandler() {
            @Override
            public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
                handleMethods(call, result);
            }
        });

        frameEventChannel = new EventChannel(flutterPlugin.getBinaryMessenger(), "deep_ar/frames");
        frameEventChannel.setStreamHandler(new EventChannel.StreamHandler() {
            @Override
            public void onListen(Object arguments, EventChannel.EventSink events) {
                frameEventSink = events;
            }

            @Override
            public void onCancel(Object arguments) {
                frameEventSink = null;
            }
        });
    }

    private void handleMethods(MethodCall call, Result result) {
        Map<String, Object> arguments = (Map<String, Object>) call.arguments;
        boolean enabled = false;

        switch (call.method) {
            case MethodStrings.initialize: // Initialize
                String licenseKey = (String) arguments.get(MethodStrings.licenseKey);
                String resolution = (String) arguments.get(MethodStrings.resolution);

                if(resolution.equals("veryHigh"))
                    resolutionPreset = CameraResolutionPreset.P1920x1080;
                 else if(resolution.equals("high"))
                    resolutionPreset = CameraResolutionPreset.P1280x720;
                 else if(resolution.equals("medium"))
                    resolutionPreset = CameraResolutionPreset.P640x480;
                 else
                    resolutionPreset = CameraResolutionPreset.P640x360;

                Log.d(TAG, "licenseKey = " + licenseKey);
                final boolean success = initializeDeepAR(licenseKey, resolutionPreset);
                if (success) {
                    setCameraXChannel(resolutionPreset);
                }
                result.success("" + resolutionPreset.getWidth() + " " + resolutionPreset.getHeight());
                break;

            case MethodStrings.switchEffect: // Switch Effect
                String effect = arguments != null ? ((String) arguments.get("effect")) : null;
                if (isClearPath(effect)) {
                    deepAR.switchEffect("effect", (String) null);
                    result.success("switchEffect cleared");
                    break;
                }
                try {
                    InputStream inputStream = _getAssetFileInputStream(effect);
                    deepAR.switchEffect("effect", inputStream);
                    inputStream.close();
                    result.success("switchEffect called successfully");
                } catch (IOException e) {
                    e.printStackTrace();
                    result.error("111", "switchEffect failed", e.getMessage());
                }
                break;

            case MethodStrings.startRecordingVideo:
                try {
                    File file = File.createTempFile("deepar_", ".mp4");
                    videoFilePath = file.getPath();
                    deepAR.startVideoRecording(videoFilePath);
                    result.success("Video recording started");

                } catch (Exception e) {
                    e.printStackTrace();
                    Log.e("DeepAR", "Error : Unable to create file");
                    videoResult(DeepArResponse.videoError, "Exception while creating file");
                    result.error("111", "Video recording failed", e.getMessage());
                }

                break;

            case MethodStrings.stopRecordingVideo:
                 deepAR.stopVideoRecording();
                 result.success("STOPPING_RECORDING");
                break;
            case "take_screenshot":
                deepAR.takeScreenshot();
                result.success("SCREENSHOT_TRIGGERED");
                break;

            case "switch_face_mask":
                String mask = arguments != null ? ((String) arguments.get("effect")) : null;
                if (isClearPath(mask)) {
                    deepAR.switchEffect("mask", (String) null);
                    result.success("switchMask called & reset success");
                    return;
                }
                try {
                    InputStream inputStream = _getAssetFileInputStream(mask);
                    deepAR.switchEffect("mask", inputStream);
                    inputStream.close();
                    result.success("switchMask called successfully");
                } catch (IOException e) {
                    e.printStackTrace();
                    result.error("111", "switchMask failed", e.getMessage());
                }

                break;

            case "switch_filter":
                String filter = arguments != null ? ((String) arguments.get("effect")) : null;
                if (isClearPath(filter)) {
                    deepAR.switchEffect("filters", (String) null);
                    result.success("switchFilter called & reset success");
                    return;
                }
                try {
                    InputStream inputStream = _getAssetFileInputStream(filter);
                    deepAR.switchEffect("filters", inputStream);
                    inputStream.close();
                    result.success("switchFilter called successfully");
                } catch (IOException e) {
                    e.printStackTrace();
                    result.error("111", "switchFilter failed", e.getMessage());
                }
                break;
            case "switchEffectWithSlot":
                String slot = ((String) arguments.get("slot"));
                String path = ((String) arguments.get("path"));
                int face = 0;
                String targetGameObject = "";

                try {
                    face = (int) arguments.get("face");
                }catch (Exception e){
                    e.printStackTrace();
                }

                try {
                    targetGameObject = ((String) arguments.get("targetGameObject"));
                }catch (Exception e){
                    e.printStackTrace();
                }

                try {

                    if (isClearPath(path) || path.toLowerCase().endsWith("none")) {
                        deepAR.switchEffect(slot, (String) null, face); // reset applied effect
                        result.success("switchEffectWithSlot reset success");
                        return;
                    }

                    InputStream inputStream = _getAssetFileInputStream(path);
                    if (targetGameObject != null && !targetGameObject.isEmpty()){
                        deepAR.switchEffect(slot, inputStream, face, targetGameObject);
                    }else{
                        deepAR.switchEffect(slot, inputStream, face);
                    }
                    inputStream.close();
                    result.success("switchEffectWithSlot called successfully");
                } catch (IOException e) {
                    e.printStackTrace();
                    result.error("111", "switchEffectWithSlot failed", e.getMessage());
                }
                break;
            case "fireTrigger":
                String trigger = ((String) arguments.get("trigger"));
                deepAR.fireTrigger(trigger);
                result.success("fireTrigger called successfully");
                break;
            case "showStats":
                enabled = ((boolean) arguments.get("enabled"));
                deepAR.showStats(enabled);
                result.success("showStats called successfully");
                break;
            case "simulatePhysics":
                enabled = ((boolean) arguments.get("enabled"));
                deepAR.simulatePhysics(enabled);
                result.success("simulatePhysics called successfully");
                break;
            case "showColliders":
                enabled = ((boolean) arguments.get("enabled"));
                deepAR.showColliders(enabled);
                result.success("showColliders called successfully");
                break;
            case "moveGameObject":
                String selectedGameObjectName = ((String) arguments.get("selectedGameObjectName"));
                String targetGameObjectName = ((String) arguments.get("targetGameObjectName"));
                deepAR.moveGameObject(selectedGameObjectName, targetGameObjectName);
                result.success("moveGameObject called successfully");
                break;

            case "changeParameter":
                String gameObject = ((String) arguments.get("gameObject"));
                String component = ((String) arguments.get("component"));
                String parameter = ((String) arguments.get("parameter"));
                Object newParameter = arguments.get("newParameter");

                if (newParameter == null){

                    float x = ((Double) arguments.get("x")).floatValue();
                    float y = ((Double) arguments.get("y")).floatValue();
                    float z = ((Double) arguments.get("z")).floatValue();
                    Object w = arguments.get("w");

                    if (w == null){
                        deepAR.changeParameterVec3(gameObject, component, parameter, x, y, z);
                        result.success("changeParameter called successfully");
                    }else{
                        float floatValueW = ((Double) w).floatValue();
                        deepAR.changeParameterVec4(gameObject, component, parameter, x, y, z, floatValueW);
                        result.success("changeParameter called successfully");
                    }
                }
                else if (newParameter instanceof Boolean){
                    deepAR.changeParameterBool(gameObject, component, parameter, (Boolean) newParameter);
                    result.success("changeParameter called successfully");
                }
                else if (newParameter instanceof Double){
                    deepAR.changeParameterFloat(gameObject, component, parameter, ((Double) newParameter).floatValue());
                    result.success("changeParameter called successfully");
                }
                else if (newParameter instanceof String) {
                    try {
                        InputStream inputStream = _getAssetFileInputStream((String) newParameter);
                        Bitmap bitmap = BitmapFactory.decodeStream(inputStream);
                        deepAR.changeParameterTexture(gameObject, component, parameter, bitmap);
                        inputStream.close();
                        result.success("changeParameter called successfully");
                    } catch (IOException e) {
                        e.printStackTrace();
                        result.error("111", "changeParameter failed", e.getMessage());
                    }
                }
                break;
            case "process_static_image":
                String imagePath = call.argument("image_path");
                String outputPath = call.argument("output_path");

                if (imagePath == null || outputPath == null) {
                    result.error("MISSING_PARAMS", "Missing image_path or output_path", null);
                    return;
                }

                processStaticImage(imagePath, outputPath, result);
                break;
            case "start_frame_capture":
                if (deepAR != null) {
                    int captureWidth = (arguments != null && arguments.get("width") instanceof Integer)
                            ? (Integer) arguments.get("width")
                            : (resolutionPreset != null ? resolutionPreset.getHeight() : 720);
                    int captureHeight = (arguments != null && arguments.get("height") instanceof Integer)
                            ? (Integer) arguments.get("height")
                            : (resolutionPreset != null ? resolutionPreset.getWidth() : 1280);
                    isFrameCaptureActive = true;
                    deepAR.setOffscreenRendering(captureWidth, captureHeight);
                }
                result.success(true);
                break;
            case "stop_frame_capture":
                isFrameCaptureActive = false;
                if (deepAR != null && surface != null) {
                    int renderW = deepAR.getRenderWidth() > 0
                            ? deepAR.getRenderWidth()
                            : (resolutionPreset != null ? resolutionPreset.getHeight() : 720);
                    int renderH = deepAR.getRenderHeight() > 0
                            ? deepAR.getRenderHeight()
                            : (resolutionPreset != null ? resolutionPreset.getWidth() : 1280);
                    deepAR.setRenderSurface(surface, renderW, renderH);
                }
                result.success(true);
                break;
            case "destroy":
                destroy();
                result.success("SHUTDOWN");
                break;
        }
    }

    private void processStaticImage(String imagePath, String outputPath, Result result) {
        try {
            // Load the image from the provided path
            Bitmap inputBitmap = BitmapFactory.decodeFile(imagePath);
            if (inputBitmap == null) {
                result.error("INVALID_IMAGE", "Could not load image from path: " + imagePath, null);
                return;
            }

            Log.d(TAG, "Processing static image: " + imagePath + " (" +
                  inputBitmap.getWidth() + "x" + inputBitmap.getHeight() + ")");

            // Use the improved DeepAR approach for static image processing
            processStaticImageImproved(inputBitmap, outputPath, result);

        } catch (Exception e) {
            Log.e(TAG, "Error processing static image: " + e.getMessage(), e);
            result.error("PROCESSING_ERROR", "Failed to process image: " + e.getMessage(), null);
        }
    }

    /**
     * Static image processing using frameAvailable callback approach (based on Java Android example)
     */
    private void processStaticImageImproved(Bitmap inputBitmap, String outputPath, Result result) {
        final File outputFile = new File(outputPath);
        final AREventListener originalListener = this;
        
        try {
            Log.d(TAG, "Starting frameAvailable-based static image processing with bitmap: " + 
                  inputBitmap.getWidth() + "x" + inputBitmap.getHeight());

            // Configure DeepAR for static image processing (following Java example)
            // Use standard DeepAR resolutions: 720x1280 for portrait mode
            int targetWidth = 720;
            int targetHeight = 1280;
            
            // Scale and crop the input image to fit DeepAR's expected dimensions
            Bitmap processedBitmap = scaleCenterCrop(inputBitmap, targetHeight, targetWidth);
            // Rotate for proper orientation (as done in Java example)
            processedBitmap = rotateBitmap(processedBitmap, 180);
            
            final int finalWidth = processedBitmap.getWidth();
            final int finalHeight = processedBitmap.getHeight();
            
            Log.d(TAG, "Image preprocessed to: " + finalWidth + "x" + finalHeight);
            
            // Disable live mode and set off-screen rendering
            deepAR.changeLiveMode(false);
            deepAR.setOffscreenRendering(finalWidth, finalHeight);
            
            Log.d(TAG, "DeepAR configured for off-screen rendering");
            
            // Convert bitmap to YUV format (as done in the Java example)
            byte[] nv21Bytes = getNV21(finalWidth, finalHeight, processedBitmap);
            ByteBuffer nv21Buffer = ByteBuffer.allocateDirect(nv21Bytes.length);
            nv21Buffer.order(ByteOrder.nativeOrder());
            nv21Buffer.put(nv21Bytes);
            nv21Buffer.position(0);
            
            Log.d(TAG, "Image converted to YUV format");
            
            final Object processingLock = new Object();
            final boolean[] processingComplete = {false};
            final boolean[] processingSuccess = {false};
            
            // Set up frameAvailable listener to capture the processed result
            deepAR.setAREventListener(new AREventListener() {
                @Override
                public void frameAvailable(Image frame) {
                    if (frame != null && !processingComplete[0]) {
                        Log.d(TAG, "Frame available - capturing processed result");
                        
                        try {
                            // Extract bitmap from the frame (following Java example)
                            final Image.Plane[] planes = frame.getPlanes();
                            final Buffer buffer = planes[0].getBuffer().rewind();
                            int pixelStride = planes[0].getPixelStride();
                            int rowStride = planes[0].getRowStride();
                            int rowPadding = rowStride - pixelStride * finalWidth;
                            
                            Bitmap bitmap = Bitmap.createBitmap(
                                finalWidth + rowPadding / pixelStride, 
                                finalHeight, 
                                Bitmap.Config.ARGB_8888
                            );
                            bitmap.copyPixelsFromBuffer(buffer);
                            
                            // Save the processed image
                            FileOutputStream outputStream = new FileOutputStream(outputFile);
                            bitmap.compress(Bitmap.CompressFormat.JPEG, 95, outputStream);
                            outputStream.flush();
                            outputStream.close();
                            
                            synchronized (processingLock) {
                                processingSuccess[0] = true;
                                processingComplete[0] = true;
                                processingLock.notify();
                            }
                            
                            Log.d(TAG, "Successfully captured and saved processed frame");
                        } catch (Exception e) {
                            Log.e(TAG, "Error processing frame", e);
                            synchronized (processingLock) {
                                processingComplete[0] = true;
                                processingLock.notify();
                            }
                        }
                    }
                }
                
                @Override public void screenshotTaken(Bitmap bitmap) {}
                @Override public void videoRecordingStarted() {}
                @Override public void videoRecordingFinished() {}
                @Override public void videoRecordingFailed() {}
                @Override public void videoRecordingPrepared() {}
                @Override public void shutdownFinished() {}
                @Override public void initialized() {}
                @Override public void faceVisibilityChanged(boolean b) {}
                @Override public void imageVisibilityChanged(String s, boolean b) {}
                @Override public void error(ARErrorType arErrorType, String s) {
                    Log.e(TAG, "DeepAR error during processing: " + s);
                    synchronized (processingLock) {
                        processingComplete[0] = true;
                        processingLock.notify();
                    }
                }
                @Override public void effectSwitched(String s) {}
            });
            
            // Feed the image to DeepAR (multiple frames as in the Java example)
            Log.d(TAG, "Feeding frames to DeepAR for processing");
            
            try {
                // Feed at least 2 frames to jumpstart tracking and rendering process
                // (as done in the Java example)
                Thread.sleep(100);
                deepAR.receiveFrame(nv21Buffer, finalWidth, finalHeight, 
                                 270, false, DeepARImageFormat.YUV_NV21, 1);
                Log.d(TAG, "First frame fed to DeepAR");
                
                Thread.sleep(100);
                deepAR.receiveFrame(nv21Buffer, finalWidth, finalHeight, 
                                 270, false, DeepARImageFormat.YUV_NV21, 1);
                Log.d(TAG, "Second frame fed to DeepAR (processing should start)");
                
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new RuntimeException("Processing interrupted", e);
            }
            
            // Wait for processing to complete
            synchronized (processingLock) {
                long startTime = System.currentTimeMillis();
                long timeoutMs = 30000; // 30 seconds timeout
                
                while (!processingComplete[0] && (System.currentTimeMillis() - startTime) < timeoutMs) {
                    try {
                        processingLock.wait(1000);
                        long elapsed = System.currentTimeMillis() - startTime;
                        if (elapsed % 5000 < 1000) {
                            Log.d(TAG, "Processing... " + (elapsed / 1000) + "s elapsed");
                        }
                    } catch (InterruptedException e) {
                        Thread.currentThread().interrupt();
                        break;
                    }
                }
                
                long totalTime = System.currentTimeMillis() - startTime;
                Log.d(TAG, "Processing completed in " + totalTime + "ms");
            }
            
            // Check if processing was successful
            if (processingSuccess[0]) {
                Log.d(TAG, "Processed image saved to: " + outputPath);
                result.success(outputPath);
            } else {
                Log.e(TAG, "Image processing failed or timed out");
                result.error("PROCESSING_ERROR", "Image processing failed or timed out", null);
            }
            
        } catch (Exception e) {
            Log.e(TAG, "Error in static image processing: " + e.getMessage(), e);
            result.error("PROCESSING_ERROR", "Failed to process image: " + e.getMessage(), null);
        } finally {
            // Restore original state
            restoreOriginalState(originalListener);
        }
    }

    /**
     * Helper method to restore DeepAR to its original state after static image processing
     */
    private void restoreOriginalState(AREventListener originalListener) {
        try {
            Log.d(TAG, "Restoring DeepAR to original state");

            // Restore live mode
            deepAR.changeLiveMode(true);

            // Restore original event listener
            deepAR.setAREventListener(originalListener);

            // Clear frame rendered callback
            deepAR.setFrameRenderedCallback(null);

            // Restore surface rendering if we have a surface
            if (surface != null && textureId > 0) {
                int width = deepAR.getRenderWidth();
                int height = deepAR.getRenderHeight();
                if (width > 0 && height > 0) {
                    deepAR.setRenderSurface(surface, width, height);
                    Log.d(TAG, "Restored surface rendering");
                }
            }

            Log.d(TAG, "Successfully restored DeepAR original state");
        } catch (Exception e) {
            Log.e(TAG, "Error restoring original state: " + e.getMessage(), e);
        }
    }

    private void destroy() {
        Log.d(TAG, "Destroying DeepAR");
        isFrameCaptureActive = false;
        frameEventSink = null;
        if (deepAR != null) {
            try {
                deepAR.setAREventListener(null);
                deepAR.release();
                deepAR = null;
            } catch (Exception e) {
                Log.e(TAG, "Error during DeepAR destroy", e);
            }
        }

        if (surface != null) {
            try {
                surface.release();
                surface = null;
            } catch (Exception e) {
                Log.e(TAG, "Error releasing surface during destroy", e);
            }
        }

        if (tempSurfaceTexture != null) {
            try {
                tempSurfaceTexture.release();
                tempSurfaceTexture = null;
            } catch (Exception e) {
                Log.e(TAG, "Error releasing surface texture during destroy", e);
            }
        }
    }

    private boolean isClearPath(String path) {
        return path == null || path.isEmpty() || path.equals("null") || path.equalsIgnoreCase("none");
    }

    private String getResetPath(){
        return null;
    }

    private void setCameraXChannel(CameraResolutionPreset resolutionPreset) {
        cameraXChannel = new MethodChannel(flutterPlugin.getBinaryMessenger(), MethodStrings.cameraXChannel);
        // Use the new SafeCameraXHandler instead of CameraXHandler
        final SafeCameraXHandler handler = new SafeCameraXHandler(activity,
                textureId, deepAR, resolutionPreset);
        cameraXChannel.setMethodCallHandler(handler);
        Log.d(TAG, "Using SafeCameraXHandler for better stability");
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {

    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        onActivityAttached(binding);
    }

    @Override
    public void onDetachedFromActivity() {
        flutterPlugin = null;
    }


    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding flutterPluginBinding) {
        flutterPlugin = flutterPluginBinding;
    }


    private boolean initializeDeepAR(String licenseKey, CameraResolutionPreset resolutionPreset) {
        try {
            // Clean up any existing resources first
            if (deepAR != null) {
                Log.d(TAG, "Cleaning up existing DeepAR instance before initialization");
                try {
                    deepAR.setAREventListener(null);
                    deepAR.release();
                } catch (Exception e) {
                    Log.e(TAG, "Error cleaning up existing DeepAR instance", e);
                }
                deepAR = null;
            }

            if (surface != null) {
                try {
                    surface.release();
                } catch (Exception e) {
                    Log.e(TAG, "Error releasing surface", e);
                }
                surface = null;
            }

            if (tempSurfaceTexture != null) {
                try {
                    tempSurfaceTexture.release();
                } catch (Exception e) {
                    Log.e(TAG, "Error releasing surface texture", e);
                }
                tempSurfaceTexture = null;
            }

            // Initialize with proper error handling
            int width = resolutionPreset.getHeight();
            int height = resolutionPreset.getWidth();

            Log.d(TAG, "Creating new DeepAR instance");
            deepAR = new DeepAR(activity);
            deepAR.setLicenseKey(licenseKey);
            deepAR.initialize(activity, this);
            deepAR.changeLiveMode(true);

            Log.d(TAG, "Creating surface texture");
            TextureRegistry.SurfaceTextureEntry entry = flutterPlugin.getTextureRegistry().createSurfaceTexture();
            tempSurfaceTexture = entry.surfaceTexture();
            tempSurfaceTexture.setDefaultBufferSize(width, height);
            surface = new Surface(tempSurfaceTexture);

            Log.d(TAG, "Setting render surface");
            deepAR.setRenderSurface(surface, width, height);
            textureId = entry.id();

            Log.d(TAG, "DeepAR initialized successfully with textureId: " + textureId);
            return true;
        } catch (Exception e) {
            Log.e(TAG, "Error initializing DeepAR", e);
            // Clean up any partially initialized resources
            if (deepAR != null) {
                try {
                    deepAR.setAREventListener(null);
                    deepAR.release();
                } catch (Exception ex) {
                    Log.e(TAG, "Error cleaning up after failed initialization", ex);
                }
                deepAR = null;
            }

            if (surface != null) {
                try {
                    surface.release();
                } catch (Exception ex) {
                    Log.e(TAG, "Error releasing surface after failed initialization", ex);
                }
                surface = null;
            }

            if (tempSurfaceTexture != null) {
                try {
                    tempSurfaceTexture.release();
                } catch (Exception ex) {
                    Log.e(TAG, "Error releasing surface texture after failed initialization", ex);
                }
                tempSurfaceTexture = null;
            }

            return false;
        }
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (channel != null) {
            channel.setMethodCallHandler(null);
        }
        if (cameraXChannel != null) {
            cameraXChannel.setMethodCallHandler(null);
        }
        if (frameEventChannel != null) {
            frameEventChannel.setStreamHandler(null);
        }
        frameEventSink = null;
    }

    @Override
    public void screenshotTaken(Bitmap bitmap) {
        CharSequence now = DateFormat.format("yyyy_MM_dd_hh_mm_ss", new Date());
        try {
            //File imageFile = new File(activity.getExternalFilesDir(Environment.DIRECTORY_PICTURES), "image_" + now + ".jpg");

            // TODO: 15/07/22 replace with correct path
            //File imageFile = new File("/storage/emulated/0/Download", "image_" + now + ".jpg");
            File imageFile = File.createTempFile("image_" + now, ".jpg");
            FileOutputStream outputStream = new FileOutputStream(imageFile);
            int quality = 100;
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, outputStream);
            outputStream.flush();
            outputStream.close();
            //MediaScannerConnection.scanFile(activity, new String[]{imageFile.toString()}, null, null);
            screenshotPath = imageFile.getPath();
            screenshotResult(DeepArResponse.screenshotTaken, "screenshot taken");
        } catch (Exception e) {
            e.printStackTrace();
        }
    }

    @Override
    public void videoRecordingStarted() {
        Log.d(TAG, "videoRecordingStarted: "+videoFilePath);
        videoResult(DeepArResponse.videoStarted, "video success");
    }

    @Override
    public void videoRecordingFinished() {
        Log.d(TAG, "videoRecordingFinished: "+videoFilePath);
        videoResult(DeepArResponse.videoCompleted, "video success");
    }

    @Override
    public void videoRecordingFailed() {
        Log.d(TAG, "videoRecordingFailed: "+videoFilePath);
        videoResult(DeepArResponse.videoError, "video failed");
    }

    @Override
    public void videoRecordingPrepared() {

    }

    @Override
    public void shutdownFinished() {

    }

    @Override
    public void initialized() {
        Log.d(TAG, "initialized : DEEPAR");
    }

    @Override
    public void faceVisibilityChanged(boolean isVisible) {
        // Send face visibility change event to Flutter
        Map<String, Object> data = new HashMap<>();
        data.put("is_visible", isVisible);
        channel.invokeMethod("on_face_visibility_changed", data);
    }

    @Override
    public void imageVisibilityChanged(String s, boolean b) {

    }

    @Override
    public void frameAvailable(Image image) {
        if (!isFrameCaptureActive || frameEventSink == null || image == null || activity == null) {
            return;
        }
        try {
            int width = image.getWidth();
            int height = image.getHeight();
            Image.Plane[] planes = image.getPlanes();
            if (planes == null || planes.length == 0) {
                return;
            }
            ByteBuffer buffer = planes[0].getBuffer();
            buffer.rewind();
            int pixelStride = planes[0].getPixelStride();
            int rowStride = planes[0].getRowStride();
            int expectedRowBytes = width * pixelStride;
            byte[] bytes = new byte[width * height * 4];

            if (rowStride == expectedRowBytes) {
                buffer.get(bytes, 0, Math.min(bytes.length, buffer.remaining()));
            } else {
                for (int row = 0; row < height; row++) {
                    buffer.position(row * rowStride);
                    buffer.get(bytes, row * width * 4, width * 4);
                }
            }

            final Map<String, Object> frameData = new HashMap<>();
            frameData.put("bytes", bytes);
            frameData.put("width", width);
            frameData.put("height", height);
            frameData.put("rotation", 0);
            frameData.put("format", "rgba");
            frameData.put("timestamp", System.currentTimeMillis());

            activity.runOnUiThread(() -> {
                if (frameEventSink != null && isFrameCaptureActive) {
                    frameEventSink.success(frameData);
                }
            });
        } catch (Exception e) {
            Log.e(TAG, "Error in frameAvailable", e);
        }
    }

    @Override
    public void error(ARErrorType arErrorType, String s) {

    }

    @Override
    public void effectSwitched(String s) {

    }

    @Override
    public boolean onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        Log.d(TAG, "onRequestPermissionsResult: "+requestCode);
        return false;
    }

    private void videoResult(DeepArResponse callerResponse, String message){
        Map<String, Object> map= new HashMap<String, Object>();
        map.put("caller", callerResponse.name());
        map.put("message", message);
        if (callerResponse == DeepArResponse.videoCompleted){
            map.put("file_path", videoFilePath);
            videoFilePath = "";
        }
        channel.invokeMethod("on_video_result", map);
    }

    private void screenshotResult(DeepArResponse callerResponse, String message){
        Map<String, Object> map= new HashMap<String, Object>();
        map.put("caller", callerResponse.name());
        map.put("message", message);
        if (callerResponse == DeepArResponse.screenshotTaken){
            map.put("file_path", screenshotPath);
            screenshotPath = "";
        }
        channel.invokeMethod("on_screenshot_result", map);
    }

    /// Handle both asset paths and file paths
    InputStream _getAssetFileInputStream(String path) throws IOException {
        if (path == null) {
            throw new IOException("Path cannot be null");
        }

        // Check if the path is a file path
        File file = new File(path);
        if (file.exists()) {
            return new FileInputStream(file);
        }

        // Fall back to asset path handling
        try {
            String assetPath = flutterPlugin
                    .getFlutterAssets()
                    .getAssetFilePathBySubpath(path);
            return flutterPlugin.getApplicationContext().getAssets().open(assetPath);
        } catch (IOException e) {
            throw new IOException("Failed to load file from path: " + path, e);
        }
    }

    // Image processing helper methods from Java Android example
    
    /**
     * Convert bitmap to YUV NV21 format (from Java example)
     */
    private byte[] getNV21(int inputWidth, int inputHeight, Bitmap scaled) {
        int[] argb = new int[inputWidth * inputHeight];
        scaled.getPixels(argb, 0, inputWidth, 0, 0, inputWidth, inputHeight);
        
        byte[] yuv = new byte[inputWidth * inputHeight * 3 / 2];
        encodeYUV420SP(yuv, argb, inputWidth, inputHeight);
        
        return yuv;
    }
    
    /**
     * Encode RGB to YUV420SP (NV21) format
     */
    private void encodeYUV420SP(byte[] yuv420sp, int[] argb, int width, int height) {
        final int frameSize = width * height;
        
        int yIndex = 0;
        int uvIndex = frameSize;
        
        int a, R, G, B, Y, U, V;
        int index = 0;
        for (int j = 0; j < height; j++) {
            for (int i = 0; i < width; i++) {
                
                a = (argb[index] & 0xff000000) >> 24; // a is not used obviously
                R = (argb[index] & 0xff0000) >> 16;
                G = (argb[index] & 0xff00) >> 8;
                B = (argb[index] & 0xff) >> 0;
                
                // well known RGB to YUV algorithm
                Y = ((66 * R + 129 * G + 25 * B + 128) >> 8) + 16;
                U = ((-38 * R - 74 * G + 112 * B + 128) >> 8) + 128;
                V = ((112 * R - 94 * G - 18 * B + 128) >> 8) + 128;
                
                // NV21 has a plane of Y and interleaved planes of VU each sampled by a factor of 2
                // meaning for every 4 Y pixels there are 1 V and 1 U. Note the sampling is every other
                // pixel AND every other scanline.
                yuv420sp[yIndex++] = (byte) ((Y < 0) ? 0 : ((Y > 255) ? 255 : Y));
                if (j % 2 == 0 && index % 2 == 0) {
                    yuv420sp[uvIndex++] = (byte) ((V < 0) ? 0 : ((V > 255) ? 255 : V));
                    yuv420sp[uvIndex++] = (byte) ((U < 0) ? 0 : ((U > 255) ? 255 : U));
                }
                
                index++;
            }
        }
    }
    
    /**
     * Scale and center crop bitmap to target dimensions
     */
    private static Bitmap scaleCenterCrop(Bitmap source, int newHeight, int newWidth) {
        int sourceWidth = source.getWidth();
        int sourceHeight = source.getHeight();
        
        float xScale = (float) newWidth / sourceWidth;
        float yScale = (float) newHeight / sourceHeight;
        float scale = Math.max(xScale, yScale);
        
        // Now get the size of the source bitmap when scaled
        float scaledWidth = scale * sourceWidth;
        float scaledHeight = scale * sourceHeight;
        
        float left = (newWidth - scaledWidth) / 2;
        float top = (newHeight - scaledHeight) / 2;
        
        RectF targetRect = new RectF(left, top, left + scaledWidth, top + scaledHeight);
        
        Bitmap dest = Bitmap.createBitmap(newWidth, newHeight, source.getConfig());
        Canvas canvas = new Canvas(dest);
        canvas.drawBitmap(source, null, targetRect, null);
        
        return dest;
    }
    
    /**
     * Rotate bitmap by specified angle
     */
    private static Bitmap rotateBitmap(Bitmap source, float angle) {
        Matrix matrix = new Matrix();
        matrix.postRotate(angle);
        return Bitmap.createBitmap(source, 0, 0, source.getWidth(), source.getHeight(), matrix, true);
    }
}
