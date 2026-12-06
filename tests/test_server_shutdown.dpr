program test_server_shutdown;
{ Server writes a large block to an accepted socket and calls shutdown()
  right away: the pending write must be flushed before FIN, so the client
  receives every byte and then a clean end. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.libuv, np.core, np.buffer, np.testing;

const
  PORT = 39873;
  SIZE = 16 shl 20;   { 16 MiB: far more than the socket buffers hold }
var
  server: INPTCPServer;
  conn: INPTCPConnect;
  total: Int64;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(10000);
  expectCalls('server write done');
  expectCalls('client end');

  server := TNPTCPServer.Create();
  server.bind('127.0.0.1', PORT);
  server.setOnClient(
    procedure(srv: INPTCPServer)
    var
      client: INPTCPStream;
      block: BufferRef;
    begin
      client := TNPTCPStream.CreateClient(srv);
      client.setOnClose(procedure begin client := nil end);
      block := Buffer.Create(SIZE);
      FillChar(block.ref^, SIZE, $5A);
      client.write(block, procedure begin called('server write done') end);
      client.shutdown;          { immediately, with the write still pending }
      srv.Clear;
    end);
  server.listen;

  total := 0;
  conn := TNPTCPStream.CreateConnect();
  conn.setOnData(procedure(data: PBufferRef) begin inc(total, data^.length) end);
  conn.setOnEnd(
    procedure
    begin
      called('client end');
      checkEq(total, SIZE, 'client received every byte before end');
    end);
  conn.setOnError(procedure(err: PNPError) begin check(false, 'client error: ' + err.ToString) end);
  conn.setOnClose(procedure begin conn := nil end);
  conn.connect('127.0.0.1', PORT);

  LoopHere;
  server := nil;
  finishTests;
end;

begin
  main;
end.
