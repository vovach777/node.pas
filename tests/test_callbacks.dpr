program test_callbacks;
{ Exceptions escaping I/O, timer, fs and close callbacks are reported through
  uncaughtExceptionHandler (not swallowed, not unwound through libuv), and the
  loop keeps running. setOnData before connect starts reading once connected. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.libuv, np.core, np.buffer, np.fs, np.testing;

const
  PORT = 39872;
var
  server: INPTCPServer;
  conn: INPTCPConnect;
  received: string;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(5000);
  uncaughtExceptionHandler :=
    procedure(E: Exception)
    begin
      called('uncaught: ' + E.Message);
    end;
  expectCalls('uncaught: in timer');
  expectCalls('uncaught: in fs callback');
  expectCalls('uncaught: in onConnect');
  expectCalls('uncaught: in onClose');
  expectCalls('early onData got the echo');
  expectCalls('loop still runs after the exceptions');

  SetTimeout(procedure begin raise Exception.Create('in timer') end, 0);

  fs.stat('/definitely/not/here',
    procedure(err: PNPError; st: puv_stat_t)
    begin
      raise Exception.Create('in fs callback');
    end);

  server := TNPTCPServer.Create();
  server.bind('127.0.0.1', PORT);
  server.setOnClient(
    procedure(srv: INPTCPServer)
    var
      client: INPTCPStream;
    begin
      client := TNPTCPStream.CreateClient(srv);
      client.setOnData(procedure(data: PBufferRef) begin client.write(data^) end);
      client.setOnEnd(procedure begin client.shutdown end);
      client.setOnClose(procedure begin client := nil end);
    end);
  server.listen;

  received := '';
  conn := TNPTCPStream.CreateConnect();
  { subscribed BEFORE connect: reading must start when the socket connects }
  conn.setOnData(
    procedure(data: PBufferRef)
    begin
      received := received + string(data^.AsUtf8String);
      if received = 'hello' then
      begin
        called('early onData got the echo');
        conn.shutdown;
        server.Clear;
      end;
    end);
  conn.setOnConnect(
    procedure
    begin
      conn.write('hello');
      raise Exception.Create('in onConnect');
    end);
  conn.setOnClose(
    procedure
    begin
      conn := nil;
      SetTimeout(procedure begin called('loop still runs after the exceptions') end, 10);
      raise Exception.Create('in onClose');
    end);
  conn.connect('127.0.0.1', PORT);

  LoopHere;
  server := nil;
  uncaughtExceptionHandler := nil;
  finishTests;
end;

begin
  main;
end.
