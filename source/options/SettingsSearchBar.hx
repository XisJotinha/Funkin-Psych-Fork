package options;

import backend.ui.PsychUIInputText;

class SettingsSearchBar extends FlxSpriteGroup
{
	public var input:PsychUIInputText;
	public var hint:FlxText;
	public var onChange:String->Void;

	public var text(get, set):String;
	public var typing(get, never):Bool;
	// so esc/enter dont go through to the menu right after typing, annoying as hell
	public var busy(get, never):Bool;

	var cooldown:Int = 0;
	var wasTyping:Bool = false;

	public function new(x:Float, y:Float, wid:Int = 420, size:Int = 20)
	{
		super(x, y);
		input = new PsychUIInputText(0, 0, wid, '', size);
		input.broadcastInputTextEvent = false;
		input.onChange = (old, cur) -> if(onChange != null) onChange(cur);
		add(input);

		hint = new FlxText(3, 1, wid - 6, 'Search settings...  (Ctrl+F)', size);
		hint.color = 0xFF8A8A8A;
		add(hint);
		scrollFactor.set();
	}

	override function update(elapsed:Float)
	{
		if(cooldown > 0) cooldown--;
		if(!typing && FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.F) focus();

		super.update(elapsed);

		if(wasTyping != typing)
		{
			wasTyping = typing;
			ClientPrefs.toggleVolumeKeys(!typing);
			if(!typing) cooldown = 2;
		}
		hint.visible = input.text.length == 0 && !typing;
	}

	public function focus()
	{
		PsychUIInputText.focusOn = input;
		input.caretIndex = input.text.length;
	}

	public function unfocus()
	{
		if (typing) PsychUIInputText.focusOn = null;
	}

	override function destroy()
	{
		if(wasTyping) ClientPrefs.toggleVolumeKeys(true);
		super.destroy();
	}

	function get_text():String
		return input.text;

	function set_text(v:String):String
	{
		input.text = v;
		input.caretIndex = v.length;
		return v;
	}

	function get_typing():Bool
		return PsychUIInputText.focusOn == input;

	function get_busy():Bool
		return typing || cooldown > 0;
}
