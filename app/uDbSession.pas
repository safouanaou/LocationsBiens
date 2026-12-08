unit uDbSession;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, IniFiles, DB, SQLDB, {$IFDEF WINDOWS}mysql56conn,{$ELSE}mysql57conn,{$ENDIF} SQLDBLib,
 uValidation;
type
 {$IFDEF WINDOWS}TProjectConnection = TMySQL56Connection;{$ELSE}TProjectConnection = TMySQL57Connection;{$ENDIF}
 TDbSession = class(TComponent)
 private
  FConnection: TProjectConnection;
  FTransaction: TSQLTransaction;
  FLoader: TSQLDBLibraryLoader;
  FPassword: string;
 public
  constructor Create(AOwner: TComponent); override;
  destructor Destroy; override;
  procedure Connect(const ConfigPath: string);
  procedure Disconnect;
  function Connected: Boolean;
  function Query(const SQL: string): TSQLQuery;
  procedure Commit;
  procedure Rollback;
  function SafeError(E: Exception): string;
  property Connection: TProjectConnection read FConnection;
  property Transaction: TSQLTransaction read FTransaction;
 end;
implementation
constructor TDbSession.Create(AOwner: TComponent);
begin
 inherited Create(AOwner);
 FConnection := TProjectConnection.Create(Self);
 FTransaction := TSQLTransaction.Create(Self);
 FConnection.Transaction := FTransaction;
 FTransaction.Database := FConnection;
 FConnection.LoginPrompt := False;
 FConnection.CharSet := 'utf8mb4';
 FConnection.SkipLibraryVersionCheck := False;
 FConnection.Options := [scoExplicitConnect, scoApplyUpdatesChecksRowsAffected];
 FLoader := TSQLDBLibraryLoader.Create(Self);
 {$IFDEF WINDOWS}FLoader.ConnectionType := 'MySQL 5.6';
 {$ELSE}FLoader.ConnectionType := 'MySQL 5.7';{$ENDIF}
end;
destructor TDbSession.Destroy;
begin
 Disconnect;
 inherited Destroy;
end;
function TDbSession.Connected: Boolean;
begin
 Result := FConnection.Connected;
end;
procedure TDbSession.Connect(const ConfigPath: string);
var C: TIniFile; Q: TSQLQuery; PortNumber: Integer;
begin
 if Connected then Exit;
 if not FileExists(ConfigPath) then
  raise EValidation.Create('config.ini absent : copiez et complétez config.example.ini près de l''exécutable.');
 C := TIniFile.Create(ConfigPath);
 try
  FConnection.HostName := C.ReadString('database','host','127.0.0.1');
  PortNumber := C.ReadInteger('database','port',3306);
  if (PortNumber < 1) or (PortNumber > 65535) then
   raise EValidation.Create('Port invalide dans config.ini.');
  FConnection.Port := PortNumber;
  FConnection.DatabaseName := C.ReadString('database','name','LocationsBiens');
  if FConnection.DatabaseName <> 'LocationsBiens' then
   raise EValidation.Create('Le nom de base doit être LocationsBiens.');
  FConnection.UserName := C.ReadString('database','user','locationsbiens_user');
  FPassword := C.ReadString('database','password','');
  FConnection.Password := FPassword;
  {$IFNDEF WINDOWS}
  if not FLoader.Enabled then begin
   FLoader.LibraryName := C.ReadString('database','client_library','');
   if FLoader.LibraryName = '' then
    raise EValidation.Create('Hors Windows, configurez client_library avec un client natif MySQL 5.7 vérifié.');
   FLoader.Enabled := True;
  end;
  {$ENDIF}
 finally C.Free; end;
 try
  {$IFDEF WINDOWS}
  {$IFNDEF CPU64}
  raise EValidation.Create('La DLL fournie exige une application Windows 64 bits.');
  {$ENDIF}
  if not FLoader.Enabled then begin
   FLoader.LibraryName := ExtractFilePath(ParamStr(0)) + 'libmysql.dll';
   if not FileExists(FLoader.LibraryName) then
    raise EValidation.Create('libmysql.dll Win64 absente près de l''exécutable.');
   FLoader.Enabled := True;
  end;
  {$ENDIF}
  FConnection.Open;
  FConnection.ExecuteDirect('SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED');
  FConnection.ExecuteDirect('SET SESSION sql_mode = ''STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION''');
  Q := Query('SELECT 1 AS ok, DATABASE() AS dbname, VERSION() AS server_version');
  try
   Q.Open;
   if (Q.FieldByName('ok').AsInteger <> 1) or
      (Q.FieldByName('dbname').AsString <> 'LocationsBiens') then
    raise EDatabaseError.Create('Test de connexion non conforme.');
  finally Q.Free; end;
  Commit;
 except
  Disconnect;
  raise;
 end;
end;
procedure TDbSession.Disconnect;
begin
 try
  if FTransaction.Active then FTransaction.Rollback;
 finally
  FConnection.Close;
 end;
end;
function TDbSession.Query(const SQL: string): TSQLQuery;
begin
 if not Connected then raise EValidation.Create('Connectez-vous à la base de données.');
 Result := TSQLQuery.Create(nil);
 Result.Database := FConnection;
 Result.Transaction := FTransaction;
 Result.SQL.Text := SQL;
end;
procedure TDbSession.Commit;
begin
 if FTransaction.Active then FTransaction.Commit;
end;
procedure TDbSession.Rollback;
begin
 if FTransaction.Active then FTransaction.Rollback;
end;
function TDbSession.SafeError(E: Exception): string;
begin
 Result := E.Message;
 if FPassword <> '' then Result := StringReplace(Result,FPassword,'***',[rfReplaceAll]);
 if not (E is EValidation) then
  Result := Format('Opération SQL interrompue. Vérifiez le serveur, le compte, les données et la bibliothèque cliente. Reconnectez-vous.%s%s', [LineEnding, Result]);
end;
end.
