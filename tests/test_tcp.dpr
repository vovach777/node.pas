program test_tcp;
{ TCP echo on 127.0.0.1: connect, many small writes, one large write,
  server-side end/close, client shutdown; loop exits by itself. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.libuv, np.core, np.buffer, np.testing;

const
  PORT = 39871;
  SMALL = 200;
  BIG_SIZE = 1 shl 20;   { 1 MiB }
var
  server: INPTCPServer;
  conn: INPTCPConnect;
  expected, received: BufferRef;
  big: BufferRef;
  i: integer;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(8000);
  expectCalls('server got client');
  expectCalls('client connected');
  expectCalls('echo complete');
  expectCalls('server client closed');

  server := TNPTCPServer.Create();
  server.bind('127.0.0.1', PORT);
  server.setOnClient(
    procedure(srv: INPTCPServer)
    var
      client: INPTCPStream;
    begin
      called('server got client');
      client := TNPTCPStream.CreateClient(srv);
      client.setOnData(procedure(data: PBufferRef) begin client.write(data^) end);
      client.setOnEnd(procedure begin client.shutdown end);
      client.setOnClose(procedure begin called('server client closed'); client := nil end);
    end);
  server.listen;

  { expected stream: SMALL short messages + one 1 MiB block }
  expected := Buffer.Null;
  for i := 1 to SMALL do
    expected := Buffer.Create([expected, Buffer.Create('msg ' + IntToStr(i) + ';')]);
  big := Buffer.Create(BIG_SIZE);
  for i := 0 to BIG_SIZE - 1 do
    big.ref[i] := byte(i xor (i shr 8));
  expected := Buffer.Create([expected, big]);

  received := Buffer.Null;
  conn := TNPTCPStream.CreateConnect();
  conn.setOnConnect(
    procedure
    var
      k: integer;
    begin
      called('client connected');
      { subscribing inside onConnect, like np.HttpConnect does;
        subscribing before connect is covered by test_callbacks }
      conn.setOnData(
        procedure(data: PBufferRef)
        begin
          received := Buffer.Create([received, data^]);
          if received.length >= expected.length then
          begin
            called('echo complete');
            checkEq(received.length, expected.length, 'echoed length');
            check(CompareMem(received.ref, expected.ref, expected.length), 'echoed bytes identical');
            conn.shutdown;
            server.Clear;          { stop listening so the loop can end }
          end;
        end);
      for k := 1 to SMALL do
        conn.write('msg ' + IntToStr(k) + ';');
      conn.write(big);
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
