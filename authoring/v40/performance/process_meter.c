/* Build with the Windows x64 ABI. Only observes the process ID supplied by the game.
 * Runs once per session, sleeps between samples, exits with the game. No network or privilege requests.
 */
typedef unsigned int U32;
typedef unsigned long long U64;
typedef unsigned short U16;
typedef void *Handle;
typedef struct { U32 cb, faults; U64 peak_set, working_set, pp, p, pnp, np, page, peakpage, private_bytes; } Memory;
typedef struct { U64 rop,wop,other,read,write,misc; } Io;
#define API __attribute__((ms_abi))
extern API U16 *GetCommandLineW(void);
extern API U16 **CommandLineToArgvW(U16*,int*);
extern API Handle OpenProcess(U32,int,U32);
extern API Handle CreateFileW(U16*,U32,U32,void*,U32,U32,Handle);
extern API int WriteFile(Handle,const void*,U32,U32*,void*);
extern API int CloseHandle(Handle);
extern API void ExitProcess(U32);
extern API U32 WaitForSingleObject(Handle,U32);
extern API int K32GetProcessMemoryInfo(Handle,Memory*,U32);
extern API int GetProcessIoCounters(Handle,Io*);
extern API int GetProcessTimes(Handle,U64*,U64*,U64*,U64*);
extern API U64 GetTickCount64(void);
static char *number(char *p,U64 n) {
 char digits[24]; int count=0;
 do { digits[count++]='0'+n%10; n/=10; } while(n);
 while(count) *p++=digits[--count];
 return p;
}
void API entry(void) {
 int argc=0; U16 **argv=CommandLineToArgvW(GetCommandLineW(),&argc);
 if(!argv||argc!=3) { ExitProcess(2);return; }
 U32 pid=0;
 for(U16 *p=argv[1];*p;++p) { if(*p<'0'||*p>'9'){ExitProcess(2);return;}pid=pid*10+*p-'0'; }
 Handle process=OpenProcess(0x100000|0x400|0x10,0,pid);
 if(!process){ExitProcess(3);return;}
 Handle file=CreateFileW(argv[2],0x40000000,1|2,0,2,0x80,0);
 if(file==(Handle)-1){CloseHandle(process);ExitProcess(4);return;}
 U32 written=0;
 static const char header[]="elapsed_ms,working_set_B,peak_working_set_B,private_B,read_B,write_B,kernel_100ns,user_100ns\r\n";
 WriteFile(file,header,sizeof(header)-1,&written,0);
 U64 start=GetTickCount64();
 do {
  Memory m={0};Io io={0}; U64 created=0,exit_time=0,kernel=0,user=0;
  m.cb=sizeof(m);
  if(!K32GetProcessMemoryInfo(process,&m,sizeof(m)))break;
  GetProcessIoCounters(process,&io);
  GetProcessTimes(process,&created,&exit_time,&kernel,&user);
  U64 vals[]={GetTickCount64()-start,m.working_set,m.peak_set,m.private_bytes,io.read,io.write,kernel,user};
  char buf[260];char *end=buf;
  for(int i=0;i<8;++i){if(i)*end++=',';end=number(end,vals[i]);}*end++='\r';*end++='\n';
  if(!WriteFile(file,buf,(U32)(end-buf),&written,0))break;
 } while(WaitForSingleObject(process,2000)==258);
 CloseHandle(file);CloseHandle(process);ExitProcess(0);
}
