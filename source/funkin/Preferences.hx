package funkin;

#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinHitbox;
#end
#if FEATURE_MOBILE_IAP
import funkin.util.mobile.InAppPurchasesUtil;
#end
import funkin.graphics.shaders.ColorblindShader;
import funkin.save.Save;
import funkin.util.WindowUtil;
import funkin.util.WindowUtil.NVIDIAReflex;
#if lime_bgfx
import lime.graphics.bgfx.BGFXRendererType;
#end
#if android
import extension.androidtools.os.Build;
import extension.androidtools.os.Build.VERSION;
import extension.androidtools.os.Build.VERSION_CODES;
#end
import funkin.util.HapticUtil.HapticsMode;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
import openfl.filters.ShaderFilter;
#if FEATURE_DISCORD_RPC
import funkin.api.discord.DiscordClient;
#end

/**
 * A core class which provides a store of user-configurable, globally relevant values.
 */
@:nullSafety
class Preferences
{
  /**
   * FPS
   * Always the refresh rate of the display on mobile, or 60 on web.
   * @default `60`
   */
  public static var framerate(get, set):Int;

  static function get_framerate():Int
  {
    #if web
    return 60;
    #elseif mobile
    var refreshRate:Int = FlxG.stage.window.displayMode.refreshRate;

    if (refreshRate < 60) refreshRate = 60;

    return refreshRate;
    #else
    return Save?.instance?.options?.framerate ?? 60;
    #end
  }

  static function set_framerate(value:Int):Int
  {
    #if web
    return 60;
    #elseif mobile
    var refreshRate:Int = FlxG.stage.window.displayMode.refreshRate;

    if (refreshRate < 60) refreshRate = 60;

    return refreshRate;
    #else
    var save:Save = Save.instance;
    save.options.framerate = value;
    Save.system.flush();

    if (!unlockedFramerate)
    {
      FlxG.updateFramerate = value;
      FlxG.drawFramerate = value;
    }

    return value;
    #end
  }

  /**
   * Whether some particularly foul language is displayed.
   * @default `true`
   */
  public static var naughtyness(get, set):Bool;

  static function get_naughtyness():Bool
  {
    #if NO_FEATURE_NAUGHTYNESS
    return false;
    #else
    return Save?.instance?.options?.naughtyness ?? true;
    #end
  }

  static function set_naughtyness(value:Bool):Bool
  {
    #if NO_FEATURE_NAUGHTYNESS
    return false;
    #else
    var save:Save = Save.instance;
    save.options.naughtyness = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * If enabled, the strumline is at the bottom of the screen rather than the top.
   * @default `false`
   */
  public static var downscroll(get, set):Bool;

  static function get_downscroll():Bool
  {
    final defaultValue:Bool = #if FEATURE_TOUCH_CONTROLS true #else false #end;
    return Save?.instance?.options?.downscroll ?? defaultValue;
  }

  static function set_downscroll(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.downscroll = value;
    Save.system.flush();
    return value;
  }

  /**
   * If disabled, flashing lights in the main menu and other areas will be less intense.
   * @default `true`
   */
  public static var flashingLights(get, set):Bool;

  static function get_flashingLights():Bool
  {
    return Save?.instance?.options?.flashingLights ?? true;
  }

  static function set_flashingLights(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.flashingLights = value;
    Save.system.flush();
    return value;
  }

  /**
   * If disabled, the camera bump synchronized to the beat.
   * @default `false`
   */
  public static var zoomCamera(get, set):Bool;

  static function get_zoomCamera():Bool
  {
    return Save?.instance?.options?.zoomCamera ?? true;
  }

  static function set_zoomCamera(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.zoomCamera = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, an FPS and memory counter will be displayed even if this is not a debug build.
   * Always disabled on release mobile builds.
   * @default `Off`
   */
  public static var debugDisplay(get, set):DebugDisplayMode;

  static function get_debugDisplay():DebugDisplayMode
  {
    #if NO_FEATURE_DEBUG_DISPLAY
    return DebugDisplayMode.Off;
    #else
    return Save?.instance?.options?.debugDisplay ?? 'Off';
    #end
  }

  static function set_debugDisplay(value:DebugDisplayMode):DebugDisplayMode
  {
    #if NO_FEATURE_DEBUG_DISPLAY
    return DebugDisplayMode.Off;
    #else
    if (value != Save.instance.options.debugDisplay) setDebugDisplayMode(value);

    var save = Save.instance;
    save.options.debugDisplay = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * Opacity of the debug display's background.
   * @default `50`
   */
  public static var debugDisplayBGOpacity(get, set):Int;

  static function get_debugDisplayBGOpacity():Int
  {
    return Save?.instance?.options?.debugDisplayBGOpacity ?? 50;
  }

  static function set_debugDisplayBGOpacity(value:Int):Int
  {
    setDebugDisplayBGOpacity(value / 100);

    var save:Save = Save.instance;
    save.options.debugDisplayBGOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, haptic feedback will be enabled.
   * @default `All`
   */
  public static var hapticsMode(get, set):HapticsMode;

  static function get_hapticsMode():HapticsMode
  {
    var value = Save?.instance?.options?.hapticsMode ?? 'All';

    return switch (value)
    {
      case 'None':
        HapticsMode.NONE;
      case 'Notes Only':
        HapticsMode.NOTES_ONLY;
      default:
        HapticsMode.ALL;
    };
  }

  static function set_hapticsMode(value:HapticsMode):HapticsMode
  {
    var string;

    switch (value)
    {
      case HapticsMode.NONE:
        string = 'None';
      case HapticsMode.NOTES_ONLY:
        string = 'Notes Only';
      default:
        string = 'All';
    };

    var save:Save = Save.instance;
    save.options.hapticsMode = string;
    Save.system.flush();
    return value;
  }

  /**
   * Multiplier of intensity for all the haptic feedback effects.
   * @default `2.5`
   */
  public static var hapticsIntensityMultiplier(get, set):Float;

  static function get_hapticsIntensityMultiplier():Float
  {
    return Save?.instance?.options?.hapticsIntensityMultiplier ?? 1;
  }

  static function set_hapticsIntensityMultiplier(value:Float):Float
  {
    var save:Save = Save.instance;
    save.options.hapticsIntensityMultiplier = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will automatically pause when tabbing out.
   * Always enabled on mobile.
   * @default `true`
   */
  public static var autoPause(get, set):Bool;

  static function get_autoPause():Bool
  {
    #if mobile
    return false;
    #else
    return Save?.instance?.options?.autoPause ?? true;
    #end
  }

  static function set_autoPause(value:Bool):Bool
  {
    #if mobile
    return false;
    #else
    if (value != Save.instance.options.autoPause) FlxG.autoPause = value;

    var save:Save = Save.instance;
    save.options.autoPause = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * If enabled, the game will automatically launch in fullscreen on startup.
   * @default `true`
   */
  public static var autoFullscreen(get, set):Bool;

  static function get_autoFullscreen():Bool
  {
    return Save?.instance?.options?.autoFullscreen ?? true;
  }

  static function set_autoFullscreen(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.autoFullscreen = value;
    Save.system.flush();
    return value;
  }

  /**
   * A global audio offset in milliseconds.
   * This is used to sync the audio.
   * @default `0`
   */
  public static var globalOffset(get, set):Int;

  static function get_globalOffset():Int
  {
    return Save?.instance?.options?.globalOffset ?? 0;
  }

  static function set_globalOffset(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.globalOffset = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will utilize VSync (or adaptive VSync) on startup.
   * @default `OFF`
   */
  public static var vsyncMode(get, set):lime.ui.WindowVSyncMode;

  static function get_vsyncMode():lime.ui.WindowVSyncMode
  {
    #if (mobile || web)
    return lime.ui.WindowVSyncMode.OFF;
    #else
    var value = Save?.instance?.options?.vsyncMode ?? 'Off';

    return switch (value)
    {
      case 'Off':
        lime.ui.WindowVSyncMode.OFF;
      case 'On':
        lime.ui.WindowVSyncMode.ON;
      case 'Adaptive':
        #if lime_bgfx
        lime.ui.WindowVSyncMode.OFF;
        #else
        lime.ui.WindowVSyncMode.ADAPTIVE;
        #end
      default:
        lime.ui.WindowVSyncMode.OFF;
    };
    #end
  }

  static function set_vsyncMode(value:lime.ui.WindowVSyncMode):lime.ui.WindowVSyncMode
  {
    #if (mobile || web)
    return lime.ui.WindowVSyncMode.OFF;
    #else
    var string;

    switch (value)
    {
      case lime.ui.WindowVSyncMode.OFF:
        string = 'Off';
      case lime.ui.WindowVSyncMode.ON:
        string = 'On';
      case lime.ui.WindowVSyncMode.ADAPTIVE:
        #if lime_bgfx
        value = lime.ui.WindowVSyncMode.OFF;
        string = 'Off';
        #else
        string = 'Adaptive';
        #end
      default:
        string = 'Off';
    };

    WindowUtil.setVSyncMode(value);

    var save:Save = Save.instance;
    save.options.vsyncMode = string;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * The NVIDIA Reflex Low Latency mode used on supported hardware.
   * @default `OFF`
   */
  public static var nvReflex(get, set):NVIDIAReflex;

  static function get_nvReflex():NVIDIAReflex
  {
    #if (mobile || web)
    return NVIDIAReflex.OFF;
    #else
    return switch (Save?.instance?.options?.nvReflex ?? 'Off')
    {
      case 'On':
        NVIDIAReflex.ON;
      case 'Boost':
        NVIDIAReflex.BOOST;
      default:
        NVIDIAReflex.OFF;
    };
    #end
  }

  static function set_nvReflex(value:NVIDIAReflex):NVIDIAReflex
  {
    #if (mobile || web)
    return NVIDIAReflex.OFF;
    #else
    var string = switch (value)
    {
      case NVIDIAReflex.ON:
        'On';
      case NVIDIAReflex.BOOST:
        'Boost';
      default:
        'Off';
    };

    WindowUtil.setReflexMode(value);

    var save:Save = Save.instance;
    save.options.nvReflex = string;
    Save.system.flush();
    return value;
    #end
  }

  #if lime_bgfx
  /**
   * The renderers to exclude from the list.
  **/
  static final BLACKLISTED_RENDERERS:Array<BGFXRendererType> = [
    #if mac BGFXRendererType.VULKAN, #end // does not work without libMoltenVk.dylib which we don't ship
    BGFXRendererType.DIRECT3D12, // actually slower, unstable, and we actually don't need it
    BGFXRendererType.WEBGPU // no questions needed
  ];

  public static var renderer(get, set):String;

  static function get_renderer():String
  {
    var value:String = Save?.instance?.options?.renderer ?? getRendererName(COUNT);

    return getAvailableRendererNames().contains(value) ? value : getRendererName(COUNT);
  }

  static function set_renderer(value:String):String
  {
    if (!getAvailableRendererNames().contains(value)) value = getRendererName(COUNT);

    var save:Save = Save.instance;
    save.options.renderer = value;
    save.flush();
    return value;
  }

  public static function getAvailableRenderers():Array<BGFXRendererType>
  {
    #if (lime_cffi && !macro)
    @:privateAccess
    var supported:Array<BGFXRendererType> = lime._internal.backend.native.NativeCFFI.lime_bgfx_get_supported_renderers();
    for (renderer in BLACKLISTED_RENDERERS) supported.remove(renderer);
    return [BGFXRendererType.COUNT].concat(supported.filter((type) -> getRendererName(type) != 'N/A'));
    #else
    return [];
    #end
  }

  public static function getAvailableRendererNames():Array<String>
  {
    return[for (type in getAvailableRenderers()) getRendererName(type)];
  }

  /**
   * Set the renderer that the game would use.
   * Must be called before the window is created.
   */
  public static function applyRenderer(value:String):Void
  {
    final rendererHint = lime.system.System.getHint('LIME_BGFX_RENDERER');
    if (rendererHint != null && rendererHint.length >= 0)
    {
      trace('$rendererHint was chosen as the renderer externally. ignoring the game\'s option.');
      return;
    }

    if (getRendererType(value) != COUNT) lime.system.System.setHint('LIME_BGFX_RENDERER', value.toLowerCase());
    #if android
    else
    {
      var isMT:Bool = false;
      if (VERSION.SDK_INT >= VERSION_CODES.S) isMT = Build.SOC_MANUFACTURER.toLowerCase().startsWith('mediatek');
      else
        isMT = Build.HARDWARE.toLowerCase().startsWith('mt');

      if (isMT) lime.system.System.setHint('LIME_BGFX_RENDERER', 'opengles');
    }
    #end
  }

  public static function getRendererName(value:BGFXRendererType):String
  {
    return switch (value)
    {
      case DIRECT3D11:
        'Direct3D11';
      case METAL:
        'Metal';
      case OPENGLES:
        'OpenGLES';
      case OPENGL:
        'OpenGL';
      case VULKAN:
        'Vulkan';
      case COUNT:
        'Auto';
      default:
        'N/A';
    };
  }

  public static function getRendererType(value:String):BGFXRendererType
  {
    return switch (value)
    {
      case 'Direct3D11':
        DIRECT3D11;
      case 'Metal':
        METAL;
      case 'OpenGLES':
        OPENGLES;
      case 'OpenGL':
        OPENGL;
      case 'Vulkan':
        VULKAN;
      default:
        COUNT;
    };
  }
  #end

  public static var unlockedFramerate(get, set):Bool;

  static function get_unlockedFramerate():Bool
  {
    #if (mobile || web)
    return false;
    #else
    return Save?.instance?.options?.unlockedFramerate ?? false;
    #end
  }

  static function set_unlockedFramerate(value:Bool):Bool
  {
    #if (mobile || web)
    return false;
    #else
    if (value != Save.instance.options.unlockedFramerate)
    {
      toggleFramerateCap(value);
    }

    var save:Save = Save.instance;
    save.options.unlockedFramerate = value;
    Save.system.flush();
    return value;
    #end
  }

  public static var enabledDiscordRPC(get, set):Bool;

  static function get_enabledDiscordRPC():Bool
  {
    return Save?.instance?.options?.enabledDiscordRPC ?? true;
  }

  static function set_enabledDiscordRPC(value:Bool):Bool
  {
    #if FEATURE_DISCORD_RPC
    toggleDiscordRPC(value);
    #end

    var save:Save = Save.instance;
    save.options.enabledDiscordRPC = value;
    Save.system.flush();
    return value;
  }

  #if FEATURE_DISCORD_RPC
  public static function toggleDiscordRPC(enable:Bool)
  {
    if (DiscordClient.instance == null) return;

    if (enable)
    {
      DiscordClient.instance.init();

      if (DiscordClient.presenceParamsCache != null)
      {
        DiscordClient.instance.setPresence(DiscordClient.presenceParamsCache);
      }
    }
    else
    {
      DiscordClient.instance.shutdown();
    }
  }
  #end

  /**
   * If >0, the game will display a semi-opaque background under the notes.
   * `0` for no background, `100` for solid black if you're freaky like that
   * @default `0`
   */
  public static var strumlineBackgroundOpacity(get, set):Int;

  static function get_strumlineBackgroundOpacity():Int
  {
    return (Save?.instance?.options?.strumlineBackgroundOpacity ?? 0);
  }

  static function set_strumlineBackgroundOpacity(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.strumlineBackgroundOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will hide the mouse when taking a screenshot.
   * @default `true`
   */
  public static var shouldHideMouse(get, set):Bool;

  static function get_shouldHideMouse():Bool
  {
    return Save?.instance?.options?.screenshot?.shouldHideMouse ?? true;
  }

  static function set_shouldHideMouse(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.shouldHideMouse = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will show a preview after taking a screenshot.
   * @default `true`
   */
  public static var fancyPreview(get, set):Bool;

  static function get_fancyPreview():Bool
  {
    return Save?.instance?.options?.screenshot?.fancyPreview ?? true;
  }

  static function set_fancyPreview(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.fancyPreview = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will show the preview only after a screenshot is saved.
   * @default `true`
   */
  public static var previewOnSave(get, set):Bool;

  static function get_previewOnSave():Bool
  {
    return Save?.instance?.options?.screenshot?.previewOnSave ?? true;
  }

  static function set_previewOnSave(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.previewOnSave = value;
    Save.system.flush();
    return value;
  }

  public static var colorblindMode(get, set):String;

  static function get_colorblindMode():String
  {
    return Save?.instance?.options?.colorblindMode ?? 'Off';
  }

  static function set_colorblindMode(value:String):String
  {
    var save:Save = Save.instance;
    save.options.colorblindMode = value;
    Save.system.flush();
    applyColorblindFilter();
    return value;
  }

  public static var colorblindSimulate(get, set):Bool;

  static function get_colorblindSimulate():Bool
  {
    return Save?.instance?.options?.colorblindSimulate ?? false;
  }

  static function set_colorblindSimulate(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.colorblindSimulate = value;
    Save.system.flush();
    applyColorblindFilter();
    return value;
  }

  public static var colorblindStrength(get, set):Int;

  static function get_colorblindStrength():Int
  {
    return Save?.instance?.options?.colorblindStrength ?? 100;
  }

  static function set_colorblindStrength(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.colorblindStrength = value;
    Save.system.flush();
    applyColorblindFilter();
    return value;
  }

  static var colorblindShader:Null<ColorblindShader> = null;
  static var colorblindFilter:Null<ShaderFilter> = null;

  /**
   * Loads the user's preferences from the save data and apply them.
   */
  public static function init():Void
  {
    // Apply the autoPause setting (enables automatic pausing on focus lost).
    FlxG.autoPause = Preferences.autoPause;

    // Apply the debugDisplay setting (enables the FPS and RAM display).
    setDebugDisplayMode(Preferences.debugDisplay);
    setDebugDisplayBGOpacity(Preferences.debugDisplayBGOpacity / 100);

    toggleFramerateCap(Preferences.unlockedFramerate);

    applyColorblindFilter();

    #if !(mobile || web)
    WindowUtil.setReflexMode(Preferences.nvReflex);
    #end

    #if mobile
    // Apply the allowScreenTimeout setting.
    lime.system.System.allowScreenTimeout = Preferences.screenTimeout;
    applyRenderScale(Preferences.renderScale);
    #end
  }

  static function applyColorblindFilter():Void
  {
    var mode:Int = switch (Preferences.colorblindMode)
    {
      case 'Protanopia':
        1;
      case 'Deuteranopia':
        2;
      case 'Tritanopia':
        3;
      default:
        0;
    }

    if (mode == 0)
    {
      FlxG.game.setFilters([]);
      return;
    }

    var shader:ColorblindShader = colorblindShader ?? new ColorblindShader();
    var filter:ShaderFilter = colorblindFilter ?? new ShaderFilter(shader);
    colorblindShader = shader;
    colorblindFilter = filter;

    shader.setSettings(mode, Preferences.colorblindStrength / 100, Preferences.colorblindSimulate);
    FlxG.game.setFilters([filter]);
  }

  static function toggleFramerateCap(unlocked:Bool):Void
  {
    #if !(mobile || web)
    FlxG.drawFramerate = unlocked ? 0 : framerate;
    FlxG.updateFramerate = unlocked ? 0 : framerate;
    #end
  }

  public static function setDebugDisplayMode(mode:DebugDisplayMode):Void
  {
    if (FlxG.game.contains(Main.debugDisplay)) FlxG.game.removeChild(Main.debugDisplay);

    if (mode == DebugDisplayMode.Off) return;

    Main.debugDisplay.isAdvanced = (mode == DebugDisplayMode.Advanced);

    FlxG.game.addChild(Main.debugDisplay);
  }

  static function setDebugDisplayBGOpacity(value:Float):Void
  {
    if (Main.debugDisplay == null) return;

    Main.debugDisplay.backgroundOpacity = value;
  }

  /**
   * If enabled, subtitles will appear during some songs and cutscenes.
   * @default `true`
   */
  public static var subtitles(get, set):Bool;

  static function get_subtitles():Bool
  {
    return Save?.instance?.options?.subtitles ?? true;
  }

  static function set_subtitles(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.subtitles = value;
    Save.system.flush();
    return value;
  }

  /**
   * Controls Scheme for the hitbox.
   * @default `4 Lanes`
   */
  public static var controlsScheme(get, set):String;

  static function get_controlsScheme():String
  {
    return Save?.instance?.options?.controlsScheme ?? "Arrows";
  }

  static function set_controlsScheme(value:String):String
  {
    var save:Save = Save.instance;
    save.options.controlsScheme = value;
    Save.system.flush();
    return value;
  }

  #if mobile
  /**
   * If enabled, device will be able to sleep on its own.
   * @default `false`
   */
  public static var screenTimeout(get, set):Bool;

  static function get_screenTimeout():Bool
  {
    return Save?.instance?.mobileOptions?.screenTimeout ?? false;
  }

  static function set_screenTimeout(value:Bool):Bool
  {
    if (value != Save.instance.mobileOptions.screenTimeout) lime.system.System.allowScreenTimeout = value;

    var save:Save = Save.instance;
    save.mobileOptions.screenTimeout = value;
    Save.system.flush();
    return value;
  }

  public static inline final RENDER_SCALE_NATIVE:Int = 0;
  public static inline final RENDER_SCALE_QUALITY:Int = 1;
  public static inline final RENDER_SCALE_BALANCED:Int = 2;
  public static inline final RENDER_SCALE_PERFORMANCE:Int = 3;

  /**
   * How much each quality steps down resolution.
   */
  public static inline final RENDER_SCALE_STEP:Float = 1.2;

  /**
   * The resolution multiplier quality level the game renders at.
   * Falls back to `detectedRenderScale` if the user has not picked one.
   */
  public static var renderScale(get, set):Int;

  static function get_renderScale():Int
  {
    return Save?.instance?.mobileOptions?.renderScale ?? detectedRenderScale;
  }

  /**
   * The fraction of the native resolution the game currently renders at.
   */
  public static var renderScaleFactor(get, never):Float;

  static function get_renderScaleFactor():Float
  {
    return getRenderScaleFactor(renderScale);
  }

  /**
   * The default render scale based on the device's performance tier.
   */
  public static var detectedRenderScale(get, never):Int;

  static function get_detectedRenderScale():Int
  {
    return switch (funkin.util.mobile.DeviceTierUtil.tier)
    {
      case LOW:
        RENDER_SCALE_BALANCED;
      case MID:
        RENDER_SCALE_QUALITY;
      case HIGH:
        RENDER_SCALE_NATIVE;
    }
  }

  static function set_renderScale(value:Int):Int
  {
    var save:Save = Save.instance;
    save.mobileOptions.renderScale = value;
    Save.system.flush();
    applyRenderScale(value);
    return value;
  }

  /**
   * Returns the fraction of the native resolution for a quality level.
   */
  public static function getRenderScaleFactor(id:Int):Float
  {
    final nativeHeight:Float = lime.system.System.getDisplay(0).currentMode.height;
    return (nativeHeight / Math.pow(RENDER_SCALE_STEP, id)) / nativeHeight;
  }

  public static function applyRenderScale(id:Int):Void
  {
    final hint:String = Std.string(getRenderScaleFactor(id));

    #if ios
    lime.system.System.setHint('IOS_RENDER_SCALE', hint);
    #elseif android
    lime.system.System.setHint('ANDROID_RENDER_SCALE', hint);
    #end
  }
  #end

  #if FEATURE_MOBILE_IAP
  /**
   * If bought, the game will not show any ads.
   * @default `false`
   */
  @:unreflective
  public static var noAds(get, set):Bool;

  @:unreflective
  static function get_noAds():Bool
  {
    if (InAppPurchasesUtil.hasInitialized) noAds = InAppPurchasesUtil.isPurchased(InAppPurchasesUtil.UPGRADE_PRODUCT_ID);
    var returnedValue = Save?.instance?.mobileOptions?.noAds ?? false;
    return returnedValue;
  }

  @:unreflective
  static function set_noAds(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.noAds = value;
    Save.system.flush();
    return value;
  }
  #end
}
