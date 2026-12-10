package funkin.play.cutscene.dialogue;

import flixel.addons.text.FlxTypeText;
import flixel.input.keyboard.FlxKey;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;

/**
 * An FlxTypeText that better accounts for text-wrapping,
 * by overriding the functions of insertBreakLines() to check the finished state.
 * Also fixes a bug where empty strings would make the typing never 'finish'.
 */
class FunkinTypeText extends FlxTypeText
{
  public var preWrapping:Bool = true;

  /**
   * Dispatches each time one or more characters are typed, including when `skip()` finishes the text.
   */
  public final onCharacterTyped:FlxSignal = new FlxSignal();

  /**
   * Dispatches each time the typing completes.
   */
  public final onCharacterTypingComplete:FlxSignal = new FlxSignal();

  /**
   * If true, text is currently typing.
   */
  public var typing(get, never):Bool;

  public function get_typing():Bool
  {
    return _typing;
  }

  /**
   * `_length` as of the end of the last `update()`, used to detect newly typed characters.
   */
  var _dispatchedLength:Int = 0;

  public function new(x:Float, y:Float, width:Int, text:String, size:Int = 8, embeddedFont:Bool = true, checkWrapping:Bool = true)
  {
    super(x, y, width, '', size, embeddedFont);
    _finalText = text;
    #if html5
    preWrapping = false;
    #else
    preWrapping = checkWrapping;
    #end
  }

  /**
   * Sets the text.
   * @param text The new text.
   */
  public function setText(text:String):Void
  {
    _finalText = text;
  }

  override public function start(?delay:Float, forceRestart:Bool = false, autoErase:Bool = false, ?skipKeys:Array<FlxKey>, ?callback:Void->Void):Void
  {
    if (delay != null)
    {
      this.delay = delay;
    }

    _typing = true;
    _erasing = false;
    paused = false;
    _waiting = false;

    if (forceRestart)
    {
      text = '';
      _length = 0;
    }

    this.autoErase = autoErase;

    if (skipKeys != null)
    {
      this.skipKeys = skipKeys;
    }

    if (callback != null)
    {
      completeCallback = callback;
    }

    if (useDefaultSound)
    {
      loadDefaultSound();
    }

    // Autocomplete if the text is empty anyway. Why bother?
    if (_finalText.length == 0)
    {
      onComplete();
      return;
    }

    if (preWrapping)
    {
      insertBreakLines();
    }
  }

  override public function onComplete():Void
  {
    super.onComplete();

    onCharacterTypingComplete.dispatch();
  }

  override public function update(elapsed:Float):Void
  {
    if (!_typing || _length < _dispatchedLength) _dispatchedLength = _length;

    super.update(elapsed);

    if (_length > _dispatchedLength) onCharacterTyped.dispatch();
    _dispatchedLength = _length;
  }

  override public function destroy():Void
  {
    FlxDestroyUtil.destroy(onCharacterTyped);
    FlxDestroyUtil.destroy(onCharacterTypingComplete);
    super.destroy();
  }

  override function insertBreakLines():Void
  {
    var saveText = text;
    var originalFinalText = _finalText;

    // See what it looks like when it's finished typing.
    text = prefix + _finalText;

    var lineCount:Int = textField.numLines;
    if (lineCount <= 0)
    {
      text = saveText;
      return;
    }

    var prefixLength:Null<Int> = prefix.length;
    var split:String = '';

    for (i in 0...lineCount)
    {
      var curLine = textField.getLineText(i);
      if (prefixLength >= curLine.length)
      {
        prefixLength -= curLine.length;
      }
      else if (prefixLength != null)
      {
        split += curLine.substr(prefixLength);
        prefixLength = null;
      }
      else
      {
        split += '\n' + curLine;
      }
    }

    _finalText = (split.length > 0 || originalFinalText.length == 0) ? split : originalFinalText;
    text = saveText;
  }
}
