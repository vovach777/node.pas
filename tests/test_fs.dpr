program test_fs;
{ np.fs: open/write/close, open/read, stat, rename, unlink, error on missing file. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.libuv, np.core, np.fs, np.testing;

var
  path, path2: UTF8String;
  data: TBytes;
  i: integer;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(5000);
  path := UTF8String(IncludeTrailingPathDelimiter(GetTempDir) + 'np_test_fs_' + IntToStr(Random(1000000)) + '.bin');
  path2 := path + '.renamed';
  SetLength(data, 100000);
  for i := 0 to High(data) do
    data[i] := byte(i * 7 + i div 256);

  expectCalls('write done');
  expectCalls('read done');
  expectCalls('stat done');
  expectCalls('missing stat error');
  expectCalls('cleanup');

  fs.open(path, np_const.uv_fs_o_wronly or np_const.uv_fs_o_creat or np_const.uv_fs_o_trunc, oct666,
    procedure(err: PNPError; f: uv_file)
    begin
      check(err = nil, 'open for write');
      if err <> nil then exit;
      fs.write(f, data,
        procedure(err: PNPError; n: size_t; buf: TBytes)
        begin
          check(err = nil, 'write');
          checkEq(n, Length(data), 'bytes written');
          fs.close(f, procedure(err: PNPError)
            begin
              called('write done');
              if err <> nil then check(false, 'close after write: ' + err.ToString) else check(true, 'close after write');

              fs.stat(path, procedure(err: PNPError; st: puv_stat_t)
                begin
                  called('stat done');
                  check(err = nil, 'stat');
                  if err = nil then
                    checkEq(st.st_size, Length(data), 'stat size');
                end);

              fs.open(path, np_const.uv_fs_o_rdonly, 0,
                procedure(err: PNPError; f2: uv_file)
                var
                  rbuf: TBytes;
                begin
                  check(err = nil, 'open for read');
                  if err <> nil then exit;
                  SetLength(rbuf, Length(data) + 10);
                  fs.read(f2, rbuf,
                    procedure(err: PNPError; n: size_t; buf: TBytes)
                    var
                      same: Boolean;
                      j: integer;
                    begin
                      called('read done');
                      check(err = nil, 'read');
                      checkEq(n, Length(data), 'bytes read');
                      same := n = size_t(Length(data));
                      if same then
                        for j := 0 to High(data) do
                          if buf[j] <> data[j] then begin same := false; break end;
                      check(same, 'read back = written');
                      fs.close(f2, procedure(err: PNPError)
                        begin
                          fs.rename(path, path2, procedure(err: PNPError)
                            begin
                              check(err = nil, 'rename');
                              fs.unlink(path2, procedure(err: PNPError)
                                begin
                                  called('cleanup');
                                  check(err = nil, 'unlink');
                                  check(not FileExists(string(path2)), 'file gone after unlink');
                                end);
                            end);
                        end);
                    end);
                end);
            end);
        end);
    end);

  fs.stat(path + '.does-not-exist', procedure(err: PNPError; st: puv_stat_t)
    begin
      called('missing stat error');
      check(err <> nil, 'stat of a missing file reports an error');
      if err <> nil then
        check(err.code < 0, 'error code is negative (libuv)');
    end);

  LoopHere;
  finishTests;
end;

begin
  main;
end.
