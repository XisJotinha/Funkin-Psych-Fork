package debug.mem;

import debug.Memory;
#if cpp
import cpp.SizeT;

// rss counter, c code by david robert nadeau
@:buildXml('<include name="../../../../source/debug/mem/build.xml" />')
@:include("memory.h")
extern class GetTotalMemory
{
	@:native("getPeakRSS")
	static function getPeakRSS():SizeT;

	@:native("getCurrentRSS")
	static function getCurrentRSS():SizeT;
}
#else
class GetTotalMemory
{
	public static function getPeakRSS():Float
	{
		var memPeak:Float;

		if(getCurrentRSS() > memPeak)
			memPeak = getCurrentRSS();

		return memPeak;
	}

	public static function getCurrentRSS():Float
	{
		return Memory.usage();
	}
}
#end
