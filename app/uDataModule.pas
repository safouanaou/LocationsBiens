unit uDataModule;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, DB, SQLDB, Forms, Variants, uDbSession, uValidation;
type
 TConfirmOwnerDelete = function(Id, PropertiesCount, RentalsCount: LongInt): Boolean of object;
 TConfirmPropertyDelete = function(Id: LongInt): Boolean of object;
 TAppData = class(TDataModule)
 private
  FRefreshQueued: Boolean;
  FSelectOwner, FSelectProperty: LongInt;
  procedure SetupEditable(Q: TSQLQuery; const TableName, KeyName: string);
  procedure BeforeEditRecord(DataSet: TDataSet);
  procedure BeforePostRecord(DataSet: TDataSet);
  procedure BeforeDeleteRecord(DataSet: TDataSet);
  procedure AfterWrite(DataSet: TDataSet);
  procedure NewRecord(DataSet: TDataSet);
  procedure DeferredRefresh(Data: PtrInt);
  procedure MarkFields(Q: TSQLQuery; const KeyName: string);
 public
  Session: TDbSession;
  Owners, Properties, Search: TSQLQuery;
  Communes: TStringList;
  CommuneFilter, SearchNom, SearchDomicile, SearchCommune, SearchPrix, SearchSurface: string;
  AverageText: string;
  OnChanged: TNotifyEvent;
  ConfirmOwnerDelete: TConfirmOwnerDelete;
  ConfirmPropertyDelete: TConfirmPropertyDelete;
  constructor Create(AOwner: TComponent); override;
  destructor Destroy; override;
  procedure Connect;
  procedure Disconnect;
  procedure RequireBrowse;
  procedure RefreshAll;
  procedure RefreshSearch;
  procedure FilterProperties(const Commune: string);
  procedure AddOwner(const Nom, Prenom, Domicile: string);
  function ResolveOwner(const Id, Nom, Prenom, Domicile: string): LongInt;
  procedure DeleteOwner(Id: LongInt);
  procedure AdjustPrice(Id: LongInt; Increase, Decrease: Currency);
  procedure Recover(E: Exception);
 end;
var AppData: TAppData;
implementation
{$R *.lfm}
constructor TAppData.Create(AOwner: TComponent);
begin
 inherited Create(AOwner);
 Session := TDbSession.Create(Self);
 Communes := TStringList.Create;
 Owners := TSQLQuery.Create(Self);
 Properties := TSQLQuery.Create(Self);
 Search := TSQLQuery.Create(Self);
 SetupEditable(Owners, 'proprietaire', 'id_proprietaire');
 SetupEditable(Properties, 'bien', 'id_bien');
 Search.Database := Session.Connection;
 Search.Transaction := Session.Transaction;
 Search.ReadOnly := True;
 Search.Options := [sqoKeepOpenOnCommit];
 AverageText := '';
end;
destructor TAppData.Destroy;
begin
 Application.RemoveAsyncCalls(Self);
 OnChanged := nil;
 ConfirmOwnerDelete := nil; ConfirmPropertyDelete := nil;
 Disconnect;
 Communes.Free;
 inherited Destroy;
end;
procedure TAppData.SetupEditable(Q: TSQLQuery; const TableName, KeyName: string);
begin
 Q.Database := Session.Connection;
 Q.Transaction := Session.Transaction;
 Q.SQL.Text := 'SELECT * FROM ' + TableName + ' ORDER BY ' + KeyName;
 Q.Options := [sqoKeepOpenOnCommit];
 Q.BeforeEdit := @BeforeEditRecord;
 Q.BeforeInsert := @BeforeEditRecord;
 Q.BeforePost := @BeforePostRecord;
 Q.BeforeDelete := @BeforeDeleteRecord;
 Q.AfterPost := @AfterWrite;
 Q.AfterDelete := @AfterWrite;
 Q.OnNewRecord := @NewRecord;
 if Q = Owners then begin
  Q.InsertSQL.Text := 'INSERT INTO proprietaire(nom,prenom,domicile) VALUES(:nom,:prenom,:domicile)';
  Q.UpdateSQL.Text := 'UPDATE proprietaire SET nom=:nom,prenom=:prenom,domicile=:domicile '+
   'WHERE id_proprietaire=:OLD_id_proprietaire AND nom=:OLD_nom '+
   'AND prenom <=> :OLD_prenom AND domicile=:OLD_domicile';
  Q.DeleteSQL.Text := 'DELETE FROM proprietaire WHERE id_proprietaire=:OLD_id_proprietaire';
 end else begin
  Q.InsertSQL.Text := 'INSERT INTO bien(proprietaire_id,genre,commune,prix,superficie,disponible) '+
   'VALUES(:proprietaire_id,:genre,:commune,:prix,:superficie,:disponible)';
  Q.UpdateSQL.Text := 'UPDATE bien SET proprietaire_id=:proprietaire_id,genre=:genre,'+
   'commune=:commune,prix=:prix,superficie=:superficie,disponible=:disponible '+
   'WHERE id_bien=:OLD_id_bien AND proprietaire_id=:OLD_proprietaire_id '+
   'AND genre=:OLD_genre AND commune=:OLD_commune AND prix=:OLD_prix '+
   'AND superficie=:OLD_superficie AND disponible=:OLD_disponible';
  Q.DeleteSQL.Text := 'DELETE FROM bien WHERE id_bien=:OLD_id_bien';
 end;
end;
procedure TAppData.MarkFields(Q: TSQLQuery; const KeyName: string);
var I: Integer;
begin
 Q.FieldByName(KeyName).ReadOnly := True;
 Q.FieldByName(KeyName).Required := False;
 Q.FieldByName(KeyName).ProviderFlags := [pfInWhere,pfInKey];
 for I := 0 to Q.FieldCount-1 do
  if (Q.Fields[I].DataType in [ftBCD,ftFMTBcd,ftFloat,ftCurrency]) and
     (Q.Fields[I] is TNumericField) then
   TNumericField(Q.Fields[I]).DisplayFormat := '0.00';
end;
procedure TAppData.Connect;
begin
 Session.Connect(ExtractFilePath(ParamStr(0)) + 'config.ini');
 RefreshAll;
end;
procedure TAppData.Disconnect;
begin
 Application.RemoveAsyncCalls(Self); FRefreshQueued := False;
 Owners.Close; Properties.Close; Search.Close;
 Session.Disconnect;
 Communes.Clear; CommuneFilter := ''; AverageText := '';
 if Assigned(OnChanged) then OnChanged(Self);
end;
procedure TAppData.RequireBrowse;
begin
 if not Session.Connected then raise EValidation.Create('Connectez-vous à la base de données.');
 if (Owners.State in [dsInsert,dsEdit]) or (Properties.State in [dsInsert,dsEdit]) then
  raise EValidation.Create('Validez ou annulez la modification dans le navigateur avant cette action.');
end;
procedure TAppData.BeforeEditRecord(DataSet: TDataSet);
begin
 RequireBrowse;
end;
procedure TAppData.NewRecord(DataSet: TDataSet);
begin
 if DataSet = Properties then begin
  DataSet.FieldByName('genre').AsString := 'maison';
  DataSet.FieldByName('disponible').AsInteger := 1;
  if CommuneFilter <> '' then DataSet.FieldByName('commune').AsString := CommuneFilter;
 end;
end;
procedure TAppData.BeforePostRecord(DataSet: TDataSet);
var D: TDataSet; Genre: string; OwnerId: LongInt; Q: TSQLQuery;
begin
 D := DataSet;
 if D = Owners then begin
  D.FieldByName('nom').AsString := RequiredText(D.FieldByName('nom').AsString,'Nom',100);
  D.FieldByName('domicile').AsString := RequiredText(D.FieldByName('domicile').AsString,'Domicile',255);
  if Trim(D.FieldByName('prenom').AsString) = '' then
   D.FieldByName('prenom').Clear
  else
   D.FieldByName('prenom').AsString := RequiredText(D.FieldByName('prenom').AsString,'Prénom',100);
 end else begin
  OwnerId := PositiveId(D.FieldByName('proprietaire_id').AsString);
  Q := Session.Query('SELECT 1 FROM proprietaire WHERE id_proprietaire=:id');
  try
   Q.ParamByName('id').AsInteger := OwnerId; Q.Open;
   if Q.IsEmpty then
    raise EValidation.CreateFmt('Propriétaire n° %d introuvable.', [OwnerId]);
  finally Q.Free; end;
  Genre := Trim(D.FieldByName('genre').AsString);
  if (Genre <> 'maison') and (Genre <> 'appartement') then
   raise EValidation.Create('Genre requis : maison ou appartement.');
  D.FieldByName('genre').AsString := Genre;
  D.FieldByName('commune').AsString := RequiredText(D.FieldByName('commune').AsString,'Commune',100);
  DecimalValue(D.FieldByName('prix').AsString,'Prix',0,9999999999.99);
  DecimalValue(D.FieldByName('superficie').AsString,'Superficie',0.01,99999999.99);
  if D.FieldByName('disponible').IsNull or
    not (D.FieldByName('disponible').AsInteger in [0,1]) then
   raise EValidation.Create('Disponible doit valoir 0 ou 1.');
 end;
end;
procedure TAppData.BeforeDeleteRecord(DataSet: TDataSet);
var Q: TSQLQuery; Id, B, L: LongInt;
begin
 RequireBrowse;
 if DataSet.IsEmpty then raise EValidation.Create('Aucun enregistrement sélectionné.');
 if DataSet = Owners then begin
  Id := DataSet.FieldByName('id_proprietaire').AsInteger;
  Q := Session.Query('SELECT (SELECT COUNT(*) FROM bien WHERE proprietaire_id=:id) AS nb,'+
    '(SELECT COUNT(*) FROM location l JOIN bien b ON b.id_bien=l.bien_id WHERE b.proprietaire_id=:id) AS nl');
  try
   Q.ParamByName('id').AsInteger := Id; Q.Open;
   B := Q.FieldByName('nb').AsInteger; L := Q.FieldByName('nl').AsInteger;
  finally Q.Free; end;
  if not Assigned(ConfirmOwnerDelete) then raise EValidation.Create('Confirmation indisponible.');
  if not ConfirmOwnerDelete(Id,B,L) then Abort;
 end else begin
  Id := DataSet.FieldByName('id_bien').AsInteger;
  if not Assigned(ConfirmPropertyDelete) then raise EValidation.Create('Confirmation indisponible.');
  if not ConfirmPropertyDelete(Id) then Abort;
 end;
end;
procedure TAppData.AfterWrite(DataSet: TDataSet);
var Inserted: Boolean; Q: TSQLQuery; Id: LongInt;
begin
 Inserted := (not DataSet.IsEmpty) and (DataSet.UpdateStatus = usInserted);
 // Post dans SQLDB est tamponné. ApplyUpdates envoie la DML ; Commit la persiste.
 TSQLQuery(DataSet).ApplyUpdates(0);
 if Inserted then begin
  Q := Session.Query('SELECT LAST_INSERT_ID()');
  try Q.Open; Id := Q.Fields[0].AsInteger; finally Q.Free; end;
  if DataSet = Owners then FSelectOwner := Id else FSelectProperty := Id;
 end;
 Session.Commit;
 if not FRefreshQueued then begin
  FRefreshQueued := True;
  Application.QueueAsyncCall(@DeferredRefresh,0);
 end;
end;
procedure TAppData.DeferredRefresh(Data: PtrInt);
begin
 FRefreshQueued := False;
 if Session.Connected then RefreshAll;
end;
procedure TAppData.RefreshAll;
var Q: TSQLQuery; OwnerId, PropertyId: LongInt;
begin
 RequireBrowse;
 OwnerId := 0; PropertyId := 0;
 if Owners.Active and not Owners.IsEmpty then OwnerId := Owners.FieldByName('id_proprietaire').AsInteger;
 if Properties.Active and not Properties.IsEmpty then PropertyId := Properties.FieldByName('id_bien').AsInteger;
 if FSelectOwner > 0 then begin OwnerId := FSelectOwner; FSelectOwner := 0; end;
 if FSelectProperty > 0 then begin PropertyId := FSelectProperty; FSelectProperty := 0; end;
 Owners.DisableControls; Properties.DisableControls;
 try
  Owners.Close; Properties.Close; Search.Close;
  Session.Commit;
  Owners.Open; MarkFields(Owners,'id_proprietaire');
  if OwnerId > 0 then Owners.Locate('id_proprietaire',OwnerId,[]);
  Communes.Clear;
  Q := Session.Query('SELECT DISTINCT commune FROM bien ORDER BY commune');
  try
   Q.Open;
   while not Q.EOF do begin Communes.Add(Q.Fields[0].AsString); Q.Next; end;
  finally Q.Free; end;
  if Communes.IndexOf(CommuneFilter) < 0 then CommuneFilter := '';
  FilterProperties(CommuneFilter);
  if PropertyId > 0 then Properties.Locate('id_bien',PropertyId,[]);
  RefreshSearch;
  Q := Session.Query('SELECT AVG(prix) AS prix_moyen FROM bien');
  try
   Q.Open;
   if Q.Fields[0].IsNull then AverageText := 'Aucun bien'
   else AverageText := FormatFloat('0.00',Q.Fields[0].AsCurrency);
  finally Q.Free; end;
  Session.Commit;
 finally Owners.EnableControls; Properties.EnableControls; end;
 if Assigned(OnChanged) then OnChanged(Self);
end;
procedure TAppData.FilterProperties(const Commune: string);
begin
 RequireBrowse;
 Properties.Close;
 CommuneFilter := Commune;
 Properties.SQL.Text := 'SELECT * FROM bien';
 if CommuneFilter <> '' then
  Properties.SQL.Add('WHERE commune=:commune');
 Properties.SQL.Add('ORDER BY id_bien');
 if CommuneFilter <> '' then
  Properties.ParamByName('commune').AsString := CommuneFilter;
 Properties.Open; MarkFields(Properties,'id_bien');
end;
procedure TAppData.RefreshSearch;
var Price, Surface: Currency; I: Integer;
begin
 RequireBrowse;
 Price := 0; Surface := 0;
 // Valider avant de fermer les résultats précédents.
 if Trim(SearchPrix) <> '' then Price := DecimalValue(SearchPrix,'Prix',0,9999999999.99);
 if Trim(SearchSurface) <> '' then Surface := DecimalValue(SearchSurface,'Superficie',0.01,99999999.99);
 Search.Close;
 Search.SQL.Text := 'SELECT p.id_proprietaire,b.id_bien,p.nom,p.domicile,b.commune,b.prix,b.superficie '+
  'FROM proprietaire p JOIN bien b ON b.proprietaire_id=p.id_proprietaire WHERE 1=1';
 if Trim(SearchNom) <> '' then Search.SQL.Add('AND p.nom LIKE :nom ESCAPE ''!''');
 if Trim(SearchDomicile) <> '' then Search.SQL.Add('AND p.domicile LIKE :domicile ESCAPE ''!''');
 if Trim(SearchCommune) <> '' then Search.SQL.Add('AND b.commune LIKE :commune ESCAPE ''!''');
 if Trim(SearchPrix) <> '' then Search.SQL.Add('AND b.prix=:prix');
 if Trim(SearchSurface) <> '' then Search.SQL.Add('AND b.superficie=:superficie');
 Search.SQL.Add('ORDER BY p.id_proprietaire,b.id_bien');
 if Trim(SearchNom) <> '' then Search.ParamByName('nom').AsString := LiteralPattern(SearchNom);
 if Trim(SearchDomicile) <> '' then Search.ParamByName('domicile').AsString := LiteralPattern(SearchDomicile);
 if Trim(SearchCommune) <> '' then Search.ParamByName('commune').AsString := LiteralPattern(SearchCommune);
 if Trim(SearchPrix) <> '' then Search.ParamByName('prix').AsCurrency := Price;
 if Trim(SearchSurface) <> '' then Search.ParamByName('superficie').AsCurrency := Surface;
 Search.Open;
 Search.FieldByName('id_proprietaire').Visible := False;
 Search.FieldByName('id_bien').Visible := False;
 for I := 0 to Search.FieldCount-1 do
  if (Search.Fields[I].DataType in [ftBCD,ftFMTBcd,ftFloat,ftCurrency]) and
     (Search.Fields[I] is TNumericField) then
   TNumericField(Search.Fields[I]).DisplayFormat := '0.00';
end;
procedure TAppData.AddOwner(const Nom, Prenom, Domicile: string);
begin
 RequireBrowse;
 RequiredText(Nom,'Nom',100); RequiredText(Domicile,'Domicile',255);
 if Trim(Prenom) <> '' then RequiredText(Prenom,'Prénom',100);
 Owners.Append;
 try
  Owners.FieldByName('nom').AsString := Trim(Nom);
  if Trim(Prenom) = '' then Owners.FieldByName('prenom').Clear
  else Owners.FieldByName('prenom').AsString := Trim(Prenom);
  Owners.FieldByName('domicile').AsString := Trim(Domicile);
  Owners.Post;
 except
  if Owners.State in [dsEdit,dsInsert] then Owners.Cancel;
  raise;
 end;
end;
function TAppData.ResolveOwner(const Id, Nom, Prenom, Domicile: string): LongInt;
var Q: TSQLQuery;
begin
 RequireBrowse;
 if Trim(Id) <> '' then Exit(PositiveId(Id));
 if (Trim(Nom) = '') and (Trim(Prenom) = '') and (Trim(Domicile) = '') then
  raise EValidation.Create('Indiquez un identifiant ou les champs du propriétaire.');
 Q := Session.Query('SELECT id_proprietaire FROM proprietaire WHERE '+
  '(:use_nom=0 OR nom=:nom) AND (:use_prenom=0 OR prenom=:prenom) '+
  'AND (:use_domicile=0 OR domicile=:domicile) LIMIT 2');
 try
  Q.ParamByName('use_nom').AsInteger := Ord(Trim(Nom)<>''); Q.ParamByName('nom').AsString := Trim(Nom);
  Q.ParamByName('use_prenom').AsInteger := Ord(Trim(Prenom)<>''); Q.ParamByName('prenom').AsString := Trim(Prenom);
  Q.ParamByName('use_domicile').AsInteger := Ord(Trim(Domicile)<>''); Q.ParamByName('domicile').AsString := Trim(Domicile);
  Q.Open;
  if Q.IsEmpty then raise EValidation.Create('Propriétaire introuvable.');
  Result := Q.Fields[0].AsInteger; Q.Next;
  if not Q.EOF then raise EValidation.Create('Plusieurs propriétaires correspondent : indiquez un identifiant.');
 finally Q.Free; end;
end;
procedure TAppData.DeleteOwner(Id: LongInt);
begin
 RequireBrowse;
 if not Owners.Locate('id_proprietaire',Id,[]) then
  raise EValidation.Create('Propriétaire introuvable ; actualisez la liste.');
 Owners.Delete; // BeforeDelete partagé avec le navigateur : une confirmation, une suppression.
end;
procedure TAppData.AdjustPrice(Id: LongInt; Increase, Decrease: Currency);
var Q: TSQLQuery;
begin
 RequireBrowse;
 if Id <= 0 then raise EValidation.Create('Numéro du bien invalide.');
 CheckPercentages(Increase,Decrease);
 Q := Session.Query('CALL sp_ajuster_prix_bien(:id,:augmentation,:diminution)');
 try
  Q.ParamByName('id').AsInteger := Id;
  Q.ParamByName('augmentation').AsCurrency := Increase;
  Q.ParamByName('diminution').AsCurrency := Decrease;
  try
   Q.ExecSQL;
   Session.Commit;
  except
   on E: EDatabaseError do begin
    if (Pos('Bien introuvable', E.Message) > 0) or
       (Pos('Prix hors limites', E.Message) > 0) or
       (Pos('Identifiant ou pourcentages invalides', E.Message) > 0) then begin
     Session.Rollback;
     raise EValidation.Create(E.Message);
    end;
    raise;
   end;
  end;
 finally Q.Free; end;
 RefreshAll;
 Properties.Locate('id_bien',Id,[]);
end;
procedure TAppData.Recover(E: Exception);
begin
 // Après erreur SQL, repartir de données autoritaires à la prochaine connexion.
 if not (E is EValidation) then Disconnect;
end;
end.
