package utils;

#if (cpp && windows)
@:cppFileCode('
#include <windows.h>
#include <stdio.h>
#include <wchar.h>

static volatile LONG nfCode = 0;
static volatile LONG nfCount = 0;
static void * volatile nfAddress = 0;
static volatile ULONG_PTR nfAccess = 0;
static volatile ULONG_PTR nfTarget = 0;
static volatile LONG nfHasTarget = 0;
static volatile DWORD nfThread = 0;
static volatile ULONGLONG nfTick = 0;
static DWORD nfMainThread = 0;
static PVOID nfHandle = 0;

static LONG CALLBACK nfHandler(PEXCEPTION_POINTERS info)
{
	if (!info || !info->ExceptionRecord) return EXCEPTION_CONTINUE_SEARCH;
	PEXCEPTION_RECORD r = info->ExceptionRecord;
	DWORD code = r->ExceptionCode;
	if ((code & 0xF0000000u) != 0xC0000000u) return EXCEPTION_CONTINUE_SEARCH;
	nfCode = (LONG)code;
	nfAddress = r->ExceptionAddress;
	nfThread = GetCurrentThreadId();
	nfTick = GetTickCount64();
	if((code == EXCEPTION_ACCESS_VIOLATION || code == EXCEPTION_IN_PAGE_ERROR) && r->NumberParameters >= 2)
	{
		nfAccess = r->ExceptionInformation[0];
		nfTarget = r->ExceptionInformation[1];
		nfHasTarget = 1;
	}
	else
		nfHasTarget = 0;
	InterlockedIncrement(&nfCount);
	return EXCEPTION_CONTINUE_SEARCH;
}

static void nfInstall()
{
	nfMainThread = GetCurrentThreadId();
	if(!nfHandle) nfHandle = AddVectoredExceptionHandler(1, nfHandler);
}

static const char *nfName(DWORD c)
{
	switch (c)
	{
		case 0xC0000005u: return "Access violation";
		case 0xC0000006u: return "In-page error";
		case 0xC000001Du: return "Illegal instruction";
		case 0xC000008Cu: return "Array bounds exceeded";
		case 0xC000008Eu: return "Float divide by zero";
		case 0xC000008Fu: return "Float inexact result";
		case 0xC0000090u: return "Float invalid operation";
		case 0xC0000091u: return "Float overflow";
		case 0xC0000093u: return "Float underflow";
		case 0xC0000094u: return "Integer divide by zero";
		case 0xC0000095u: return "Integer overflow";
		case 0xC0000096u: return "Privileged instruction";
		case 0xC00000FDu: return "Stack overflow";
		case 0xC0000374u: return "Heap corruption";
		case 0xC0000409u: return "Stack buffer overrun";
		default: return "Native exception";
	}
}

static ::String nfText()
{
	if(nfCount == 0) return ::String();
	DWORD code = (DWORD)nfCode;
	ULONG_PTR addr = (ULONG_PTR)nfAddress;
	ULONG_PTR off = addr;
	char mod[MAX_PATH * 3];
	mod[0] = 0;
	HMODULE m = 0;
	if(GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCWSTR)nfAddress, &m) && m)
	{
		wchar_t wide[MAX_PATH];
		DWORD n = GetModuleFileNameW(m, wide, MAX_PATH);
		if(n > 0 && n < MAX_PATH)
		{
			wide[n] = 0;
			const wchar_t *base = wcsrchr(wide, (wchar_t)92);
			base = base ? base + 1 : wide;
			WideCharToMultiByte(CP_UTF8, 0, base, -1, mod, (int)sizeof(mod), NULL, NULL);
		}
		off = addr - (ULONG_PTR)m;
	}
	char access[200];
	access[0] = 0;
	if (nfHasTarget)
	{
		const char *how = nfAccess == 0 ? "reading" : (nfAccess == 1 ? "writing" : (nfAccess == 8 ? "running code at" : "using"));
		snprintf(access, sizeof(access), ", %s address 0x%llX%s", how, (unsigned long long)nfTarget,
			nfTarget < 0x10000 ? " (a null object)" : "");
	}
	char buf[1024];
	snprintf(buf, sizeof(buf), "%s (code 0x%08lX)%s, at %s+0x%llX, on the %s thread, %llu ms before this report, %ld native errors this run",
		nfName(code), (unsigned long)code, access, mod[0] ? mod : "unknown module", (unsigned long long)off,
		nfThread == nfMainThread ? "main" : "a background", (unsigned long long)(GetTickCount64() - nfTick), (long)nfCount);
	return ::String::create(buf);
}
')
#end
class NativeFault
{
	public static function install():Void
	{
		#if(cpp && windows)
		untyped __cpp__('nfInstall()');
		#end
	}

	public static function text():String
	{
		#if(cpp && windows)
		var s:String = untyped __cpp__('nfText()');
		return s;
		#else
		return null;
		#end
	}
}
