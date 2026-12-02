package debug;

import flixel.FlxG;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.filters.DropShadowFilter;
import openfl.system.System;
import debug.mem.GetTotalMemory;

/**
	The FPS class provides an easy-to-use monitor to display
	the current frame rate of an OpenFL project
**/
class FPSCounter extends TextField
{
public var style:String = 'Simple';
	/**
		The current frame rate, expressed using frames-per-second
	**/
	public var currentFPS(default, null):Int;

	/**
		The current memory usage (WARNING: this is NOT your total program memory usage, rather it shows the garbage collector memory)
	**/
	public var memoryMegas(get, never):Float;

	@:noCompletion private var times:Array<Float>;

	// real ram, the gc number lies its ass off on big charts
	public static function currentRAM():Float
		return GetTotalMemory.getCurrentRSS();

	public static function peakRAM():Float
		return GetTotalMemory.getPeakRSS();

	public function new(x:Float = 10, y:Float = 10, color:Int = 0x000000)
	{
		super();

		this.x = x;
		this.y = y;

		currentFPS = 0;
		selectable = false;
		mouseEnabled = false;
		defaultTextFormat = new TextFormat(Paths.font("jetbrains.ttf"), 14, color);
		autoSize = LEFT;
		multiline = true;
		text = "FPS: ";
		filters = [for(i in 0...4) new DropShadowFilter(1, i * 90, 0x000000, 1, 0, 0, 1, 1)];

		times = [];
	}

	var deltaTimeout:Float = 0.0;

	// Event Handlers
	private override function __enterFrame(deltaTime:Float):Void
	{
		final now:Float = haxe.Timer.stamp() * 1000;
		times.push(now);
		// shift() is a memmove, at 5k fps that's a lot of them
		var old = 0;
		while(old < times.length && times[old] < now - 1000) old++;
		if(old > 0) times.splice(0, old);
		// prevents the overlay from updating every frame, why would you need to anyways @crowplexus
		if (deltaTimeout < 50) {
			deltaTimeout += deltaTime;
			return;
		}

		currentFPS = (ClientPrefs.data.uncappedFramerate || times.length < FlxG.updateFramerate) ? times.length : FlxG.updateFramerate;		
		updateText();
		deltaTimeout = 0.0;
	}

	public dynamic function updateText():Void { // so people can override it in hscript
		text = 'FPS: ${currentFPS}'
		+ '\nMemory: ${flixel.util.FlxStringUtil.formatBytes(currentRAM())} / ${flixel.util.FlxStringUtil.formatBytes(peakRAM())}';

		textColor = 0xFFFFFFFF;
		if (!ClientPrefs.data.uncappedFramerate && currentFPS < FlxG.drawFramerate * 0.5)
			textColor = 0xFFFF0000;
	}

	inline function get_memoryMegas():Float
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE);
}
