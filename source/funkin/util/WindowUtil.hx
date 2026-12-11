package funkin.util;

import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Int64;
import lime.graphics.bgfx.BGFX;

using StringTools;

/**
 * Utilities for operating on the current window, such as changing the title.
 */
@:nullSafety
@:noPatch
class WindowUtil
{
  #if (desktop || html5)
  static var wasMaximizedBeforeFullscreen:Bool = false;
  static var fullscreenRequested:Bool = false;
  static var fullscreenKeyDown:Bool = false;
  #end
  static var BGFX_RESET_FLAGS:Int = BGFX.RESET_FLIP_AFTER_RENDER;

  /**
   * Sanitizes a URL via a regex.
   *
   * @param targetUrl The URL to sanitize.
   * @return The sanitized URL, or an empty string if the URL is invalid.
   */
  public static function sanitizeURL(targetUrl:String):String
  {
    targetUrl = (targetUrl ?? '').trim();
    if (targetUrl == '')
    {
      return '';
    }

    var lowerUrl:String = targetUrl.toLowerCase();
    if (!lowerUrl.startsWith('http:') && !lowerUrl.startsWith('https:'))
    {
      targetUrl = 'http://' + targetUrl;
    }

    final URL_REGEX:EReg = ~/^https?:\/?\/?(?:www\.)?[-a-zA-Z0-9@:%_\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b(?:[-a-zA-Z0-9()@:%_\+.~#?&\/=]*)$/;
    if (URL_REGEX.match(targetUrl))
    {
      return URL_REGEX.matched(0);
    }

    return '';
  }

  /**
   * Runs platform-specific code to open a URL in a web browser.
   * @param targetUrl The URL to open.
   */
  public static function openURL(targetUrl:String):Void
  {
    // Ensure you can't open protocols such as steam://, file://, etc
    var protocol:Array<String> = targetUrl.split('://');
    if (protocol.length == 1)
    {
      targetUrl = 'https://${targetUrl}';
    }
    else if (protocol[0] != 'http' && protocol[0] != 'https')
    {
      throw 'openURL can only open http and https links.';
    }

    targetUrl = targetUrl.split('?')[0].split('#')[0];

    #if FEATURE_OPEN_URL
    targetUrl = sanitizeURL(targetUrl);
    if (targetUrl == '')
    {
      throw 'Invalid URL: "$targetUrl"';
    }

    #if linux
    Sys.command('/usr/bin/xdg-open', [targetUrl]);
    #else
    // This should work on Windows and HTML5.
    FlxG.openURL(targetUrl);
    #end
    #else
    throw 'Cannot open URLs on this platform.';
    #end
  }

  #if FEATURE_DEBUG_TRACY
  /**
   * Initialize Tracy.
   * NOTE: Call this from the main thread ONLY!
   */
  public static function initTracy():Void
  {
    var appInfoMessage = funkin.util.logging.CrashHandler.buildSystemInfo();

    trace("Friday Night Funkin': Connection to Tracy profiler successful.");

    // Post system info like Git hash
    cpp.vm.tracy.TracyProfiler.messageAppInfo(appInfoMessage);

    cpp.vm.tracy.TracyProfiler.setThreadName('main');
  }
  #end

  /**
   * Dispatched when the game window is closed.
   */
  public static var windowExit:FlxTypedSignal<Int->Void> = new FlxTypedSignal<Int->Void>();

  /**
   * Wires up FlxSignals that happen based on window activity.
   * For example, we can run a callback when the window is closed.
   */
  public static function initWindowEvents():Void
  {
    // onExit is called when the game window is closed.
    openfl.Lib.current.stage.application.onExit.add(function(exitCode:Int):Void
    {
      windowExit.dispatch(exitCode);
    });

    #if (desktop || html5)
    fullscreenRequested = openfl.Lib.application.window.fullscreen;

    openfl.Lib.current.stage.addEventListener(openfl.events.KeyboardEvent.KEY_DOWN, (e:openfl.events.KeyboardEvent) ->
    {
      #if FEATURE_HAXEUI
      if (funkin.util.HaxeUIFocusUtil.isFocused())
      {
        return;
      }
      #end

      for (key in PlayerSettings.player1.controls.getKeysForAction(WINDOW_FULLSCREEN))
      {
        // FlxG.stage.focus is set to null by the debug console stuff,
        // so when that's in focus, we don't want to toggle fullscreen using F
        // (annoying when tying "FlxG" in console... lol)
        #if FLX_DEBUG
        @:privateAccess
        if (FlxG.game.debugger.visible)
        {
          return;
        }
        #end

        if (e.keyCode == key)
        {
          if (fullscreenKeyDown) return;
          fullscreenKeyDown = true;

          final window = openfl.Lib.application.window;
          trace('WINDOW  F11 pressed (fullscreen=${window.fullscreen}, requested=${fullscreenRequested}, maximized=${window.maximized})');

          if (fullscreenRequested)
          {
            window.fullscreen = false;
            fullscreenRequested = false;
            trace('WINDOW  Requested fullscreen=false (fullscreen=${window.fullscreen}, maximized=${window.maximized})');

            // Windows finishes leaving fullscreen asynchronously. Restore the
            // maximized state after that transition has completed.
            if (wasMaximizedBeforeFullscreen)
            {
              haxe.Timer.delay(() ->
              {
                trace('WINDOW  Fullscreen transition (fullscreen=${window.fullscreen}, maximized=${window.maximized})');
                if (!window.fullscreen && !window.maximized)
                {
                  window.maximized = true;
                  trace('WINDOW  Restored maximized state (fullscreen=${window.fullscreen}, maximized=${window.maximized})');
                }
              }, 100);
            }
            wasMaximizedBeforeFullscreen = false;
          }
          else
          {
            wasMaximizedBeforeFullscreen = window.maximized;
            window.fullscreen = true;
            fullscreenRequested = true;
            trace('WINDOW  Requested fullscreen=true (fullscreen=${window.fullscreen}, maximized=${window.maximized})');
          }

          break;
        }
      }
    });

    openfl.Lib.current.stage.addEventListener(openfl.events.KeyboardEvent.KEY_UP, (e:openfl.events.KeyboardEvent) ->
    {
      for (key in PlayerSettings.player1.controls.getKeysForAction(WINDOW_FULLSCREEN))
      {
        if (e.keyCode == key)
        {
          fullscreenKeyDown = false;
          break;
        }
      }
    });
    #end
  }

  /**
   * Sets the title of the application window.
   * @param value The title to use.
   */
  public static function setWindowTitle(value:String):Void
  {
    lime.app.Application.current.window.title = value;
  }

  /**
   * Shows an error dialog with an error icon.
   * @param name The title of the dialog window.
   * @param desc The error message to display.
   */
  public static function showError(name:String, desc:String):Void
  {
    alert(lime.ui.MessageBoxType.ERROR, desc, name);
  }

  /**
   * Shows a warning dialog with a warning icon.
   * @param name The title of the dialog window.
   * @param desc The warning message to display.
   */
  public static function showWarning(name:String, desc:String):Void
  {
    alert(lime.ui.MessageBoxType.WARNING, desc, name);
  }

  /**
   * Shows an information dialog with an information icon.
   * @param name The title of the dialog window.
   * @param desc The information message to display.
   */
  public static function showInformation(name:String, desc:String):Void
  {
    alert(lime.ui.MessageBoxType.INFORMATION, desc, name);
  }

  /**
   * Displays a native system alert dialog.
   * @param type The type/severity icon of the message box (e.g. ERROR, WARNING, INFORMATION). Defaults to INFORMATION.
   * @param message The main body content/description of the alert dialog.
   * @param title The title text displayed in the window header.
   * @param buttons Optional list of custom button labels for the dialog.
   */
  public static function alert(type:lime.ui.MessageBoxType = INFORMATION, ?message:String, ?title:String, ?buttons:Array<String>) {
    @:privateAccess
    FlxG.sound?.onFocusLost();

    if (lime.app.Application.current.window != null)
    {
      lime.app.Application.current.window.alert(type, message, title, buttons);
    }
    else
    {
      lime.app.Application.current.alert(type, message, title, buttons);
    }

    @:privateAccess
    FlxG.sound?.onFocus();
  }

  /**
   * Modifies the VSync mode of the application window.
   * @param value The desired VSync mode to use.
   */
  public static function setVSyncMode(value:lime.ui.WindowVSyncMode):Void
  {
    #if lime_bgfx
    if (value == OFF)
    {
      BGFX_RESET_FLAGS &= ~BGFX.RESET_VSYNC;
    }
    else
    {
      BGFX_RESET_FLAGS |= BGFX.RESET_VSYNC;
    }
    applyBGFXResetFlags();
    #else
    var res:Bool = FlxG.stage.application.window.setVSyncMode(value);

    // SDL_GL_SetSwapInterval returns the value we assigned on success, https://wiki.libsdl.org/SDL2/SDL_GL_GetSwapInterval#return-value.
    // In lime, we can compare this to the original value to get a boolean.
    if (!res)
    {
      trace('Failed to set VSync mode to ' + value);
      FlxG.stage.application.window.setVSyncMode(lime.ui.WindowVSyncMode.OFF);
    }
    #end
  }

  /**
   * Modifies the NVIDIA Reflex Low Latency mode of the application.
   * @param mode The desired mode to use.
  **/
  public static function setReflexMode(mode:NVIDIAReflex):Void
  {
    #if lime_bgfx
    BGFX_RESET_FLAGS = (BGFX_RESET_FLAGS & ~BGFX.RESET_LOW_LATENCY_MASK) | (mode << BGFX.RESET_LOW_LATENCY_SHIFT);

    applyBGFXResetFlags();
    #end
  }

  /**
   * Returns wether the hardware is compatible with NVIDIA Reflex Low Latency.
   * @return boolean
  **/
  public static function supportsReflex():Bool
  {
    return (BGFX.getCaps().supported & BGFX.CAPS_LOW_LATENCY) == BGFX.CAPS_LOW_LATENCY;
  }

  public static function applyBGFXResetFlags():Void
  {
    #if lime_bgfx
    BGFX.reset(BGFX_RESET_FLAGS);
    #end
  }
}

enum abstract NVIDIAReflex(Int) from Int to Int from UInt to UInt
{
  /**
   * Disable NVIDIA Reflex Low Latency.
  **/
  public var OFF = 0;

  /**
   * Enable NVIDIA Reflex Low Latency.
   * Syncs the CPU and GPU workload to reduce latency.
  **/
  public var ON = 1;

  /**
   * Enable NVIDIA Reflex Low Latency in boost mode.
   * Syncs the CPU and GPU workload to reduce latency, allows the GPU to stay on high clocks even in light loads.
  **/
  public var BOOST = 2;
}
