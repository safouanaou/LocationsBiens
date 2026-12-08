program connection_probe;
{$mode objfpc}{$H+}{$codepage utf8}
uses {$IFDEF UNIX}cwstring,{$ENDIF} SysUtils, SQLDB, uDbSession;
var S: TDbSession; Q: TSQLQuery;
begin
 S := TDbSession.Create(nil);
 try
  try
   if ParamCount <> 1 then raise Exception.Create('Usage: connection_probe chemin/config.ini');
   S.Connect(ParamStr(1));
   Q := S.Query('SELECT VERSION() AS version, DATABASE() AS dbname');
   try
    Q.Open;
    WriteLn('PASS SQLDB ', Q.FieldByName('version').AsString, ' ',Q.FieldByName('dbname').AsString);
   finally Q.Free; end;
   S.Commit;
  except on E: Exception do begin WriteLn(S.SafeError(E)); Halt(1); end; end;
 finally S.Free; end;
end.
