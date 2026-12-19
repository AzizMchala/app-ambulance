"""Recette locale sur fleet_test_api de test, API locale de test :8083."""
import concurrent.futures
import json
import os
import subprocess
import urllib.error
import urllib.request
import secrets
import uuid

run = secrets.token_hex(4)
password = secrets.token_hex(12)
hashed = subprocess.check_output([os.getenv("PHP", "php"), "-r",
    "echo password_hash(stream_get_contents(STDIN), PASSWORD_BCRYPT);"], input=password.encode()).decode()
seed = "START TRANSACTION;\n"
for i, role in enumerate(["RESPONDER","PARAMEDIC","PATIENT","RESPONDER","PARAMEDIC"],1):
    seed += f"""INSERT INTO users(full_name,email,password_hash,role,created_at)
        VALUES('Test {i}','{run}u{i}@example.test','{hashed}','{role}',UTC_TIMESTAMP());\n"""
seed += f"""INSERT INTO fleet_admins SELECT id FROM users WHERE email='{run}u1@example.test';
COMMIT;"""
subprocess.run([os.getenv("MYSQL","mysql"),"--no-defaults","-h","127.0.0.1","-P","3308",
                "-u","urgences_sos","fleet_test_api"],check=True,input=seed.encode())

def call(path="", body=None, user=1, expected=200, method=None):
    req = urllib.request.Request("http://127.0.0.1:8083/api/"+path,
        data=None if body is None else json.dumps(body).encode(),
        headers={"Content-Type":"application/json","Authorization":"Bearer "+tokens[user]} if user else
        {"Content-Type":"application/json"},method=method)
    try:
        response = urllib.request.urlopen(req,timeout=15)
    except urllib.error.HTTPError as e:
        response = e
    data = response.read()
    if expected is None:
        return response.status
    assert response.status==expected,(path,response.status,data)
    return json.loads(data)

sessions = {i:call("auth/login",{"email":f"{run}u{i}@example.test","password":password},None)
          for i in range(1,6)}
tokens = {i:session["accessToken"] for i,session in sessions.items()}
call("fleet",user=3,expected=403)
alert = dict(clientRequestId=str(uuid.uuid4()),locationSource="MANUAL",address="Test - Tunis")
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    results = pool.map(lambda _:call("sos",alert,user=3,expected=None),range(2))
    assert sorted(results)==[200,201]
sos_id=call("sos",alert,user=3)["id"]
call("sos",dict(alert,clientRequestId=str(uuid.uuid4())),user=3,expected=409)
assert [item["request"]["id"] for item in call("responder/sos?status=PENDING")["items"]]==[sos_id]
call(f"responder/sos/{sos_id}/status",dict(status="ACCEPTED"),method="PATCH")
assert call(f"sos/{sos_id}",user=3)["status"]=="ACCEPTED"
v = dict(registration="TN-"+run,label="Test",vehicleType="BASIC",governorate="Tunis")
call("fleet/vehicle",dict(v,governorate="Inconnu"),expected=400)
call("fleet/vehicle",dict(v,bodyStyle="UNKNOWN"),expected=400)
call("fleet/vehicle",v,user=4,expected=403)
vid=call("fleet/vehicle",v)["id"]
assert call("fleet")["vehicles"][0]["governorate"]=="Tunis"
assert call("fleet")["vehicles"][0]["body_style"]=="VAN"
call("fleet/vehicle",v,expected=409)
p=call("fleet/profile",dict(userId=sessions[2]["user"]["id"],professionalId="M1"+run))["id"]
call("fleet/profile",dict(userId=sessions[5]["user"]["id"],professionalId="M2"+run))
assign=dict(id=vid,version=0,userId=sessions[2]["user"]["id"])
call("fleet/assign",assign,expected=409)
call("fleet/approve",dict(id=p,version=0,approved=True),user=2,expected=403)
call("fleet/approve",dict(id=p,version=0,approved=True))
qr=call("fleet")["vehicles"][0]["qr_key"]
assert str(uuid.UUID(qr))==qr
call("fleet/history/"+qr,user=3,expected=403)
call("fleet/history/"+qr,user=5,expected=404)
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    attempts=list(pool.map(lambda i:call("fleet/vehicle",dict(v,registration=f"DUO{i}"+run,label="Z Test",userId=assign["userId"]),expected=None),range(2)))
assert sorted(attempts)==[200,409],attempts
assigned=[x for x in call("fleet")["vehicles"] if x["paramedic_user_id"]==assign["userId"]]
assert len(assigned)==1 and assigned[0]["qr_key"]!=qr
call("fleet/assign",assign,expected=409)
call("fleet/archive",dict(id=assigned[0]["id"],version=0))
crew=dict(name="Equipe "+run,members=[dict(name="Nour",specialty="Infirmière"),dict(name="Ali",specialty="Médecin")])
call("fleet/team",crew,user=4,expected=403)
tid=call("fleet/team",crew)["id"]
call("fleet/assign",dict(assign,teamId=tid))
assert next(t for t in call("fleet",user=2)["teams"] if t["id"]==tid)["members"][1]["name"]=="Ali"
call("fleet/vehicle",dict(v,registration="Z"+run,teamId=tid),expected=409)
call("fleet/deleteTeam",dict(id=tid,version=0),expected=409)
call("fleet/vehicle",dict(v,id=vid,version=1,governorate="Sfax"),user=2,expected=403)
call("fleet/vehicle",dict(v,id=vid,version=1,governorate="Sfax",bodyStyle="SUV"))
assert call("fleet")["vehicles"][0]["body_style"]=="SUV"
assert call("fleet")["vehicles"][0]["qr_key"]==qr
assert call("fleet/history/"+qr,user=2)["body_style"]=="SUV"
assert call("fleet")["vehicles"][0]["governorate"]=="Sfax"
call("fleet/assign",assign,expected=409)
assert not call("fleet",user=5)["vehicles"]
eq=dict(ambulanceId=vid,name="Kit",quantity=2,operational=True)
call("fleet/equipment",eq,user=5,expected=403)
call("fleet/equipment",dict(eq,quantity=0),expected=400)
eid=call("fleet/equipment",eq,user=2)["id"]
call("fleet/equipment",dict(eq,id=eid,version=0,quantity=3))
call("fleet/deleteEquipment",dict(id=eid,version=1,ambulanceId=vid))
slot=dict(ambulanceId=vid,startAt="2030-01-01T08:00:00Z",endAt="2030-01-01T10:00:00Z")
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    assert sorted(pool.map(lambda _:call("fleet/slot",slot,expected=None),range(2)))==[200,409]
sid=call("fleet/slot",dict(slot,startAt=slot["endAt"],endAt="2030-01-01T11:00:00Z"))["id"]
call("fleet/deleteSlot",dict(ambulanceId=vid,id=sid,version=0))
for cycle in range(2):
    if cycle:
        call(f"responder/sos/{sos_id}/status",dict(status="IN_PROGRESS"),method="PATCH")
    assert [s["id"] for s in call("fleet")["requests"]]==[sos_id]
    vehicle=call("fleet")["vehicles"][0]
    reservation=dict(id=vid,version=vehicle["version"],sosId=sos_id)
    mid=call("fleet/reserve",reservation)["id"]
    assert not call("fleet")["requests"]
    call("fleet/reserve",reservation,expected=409)
    call("fleet/archive",dict(id=vid,version=vehicle["version"]+1),expected=409)
    call("fleet/availability",dict(id=vid,version=vehicle["version"]+1,status="AVAILABLE"),user=2,expected=409)
    call("fleet/team",dict(crew,id=tid,version=0),expected=409)
    call("fleet/deleteTeam",dict(id=tid,version=0,ambulanceId=vid),expected=409)
    call("fleet/archiveProfile",dict(id=p,version=1),expected=409)
    call("fleet/deleteProfile",dict(id=p,version=1),expected=409)
    call("fleet/approve",dict(id=p,version=1,approved=False,reason="Test"),expected=409)
    call(f"responder/sos/{sos_id}/status",dict(status="IN_PROGRESS"),expected=409,method="PATCH")
    call("fleet/advance",dict(id=mid,version=0,status="COMPLETED"),expected=409)
    steps=["EN_ROUTE","CANCELLED"] if not cycle else ["EN_ROUTE","ON_SITE","TRANSPORTING","ARRIVED","COMPLETED"]
    for i,status in enumerate(steps):
        call("fleet/advance",dict(id=mid,version=i,status=status),user=2)
        if status=="EN_ROUTE":
            history=call(f"responder/sos/{sos_id}/history")
            assert sum(event["newStatus"]=="IN_PROGRESS" for event in history)==cycle+1
    assert call("fleet")["vehicles"][0]["status"]=="AVAILABLE"
assert call(f"responder/sos/{sos_id}")["request"]["status"]=="COMPLETED"
call("fleet/archiveProfile",dict(id=p,version=1))
call("fleet",user=2,expected=403)
call("fleet/archive",dict(id=vid,version=call("fleet")["vehicles"][0]["version"]))
assert not call("fleet")["vehicles"]
vid=call("fleet/vehicle",dict(v,registration="NEW-"+run))["id"]
new_agent=dict(id=vid,version=0,name="Agent test",professionalId="T"+run,approved=True)
call("fleet/createAndAssign",new_agent,user=4,expected=403)
call("fleet/createAndAssign",dict(new_agent,approved=False),expected=409)
call("fleet/createAndAssign",dict(new_agent,professionalId="M2"+run),expected=409)
call("fleet/createAndAssign",new_agent)
assert call("fleet")["vehicles"][0]["paramedic_user_id"]
call("fleet/createAndAssign",dict(new_agent,version=1,professionalId="X"+run),expected=409)
repair=dict(id=vid,version=1,status="MAINTENANCE")
call("fleet/availability",dict(repair,reason="Freins"))
vehicle=call("fleet")["vehicles"][0]
assert vehicle["status"]=="MAINTENANCE" and vehicle["maintenance_reason"]=="Freins"
call("fleet/availability",dict(id=vid,version=2,status="AVAILABLE"))
vehicle=call("fleet")["vehicles"][0]
assert vehicle["status"]=="AVAILABLE" and vehicle.get("maintenance_reason") is None
agent=next(x for x in call("fleet")["profiles"] if x["user_id"]==vehicle["paramedic_user_id"])
key=dict(id=agent["id"],version=agent["version"])
call("fleet/deleteProfile",key,user=4,expected=403)
call("fleet/approve",dict(key,approved=False,reason=" "),expected=400)
assert call("fleet")["vehicles"][0]["paramedic_user_id"]==agent["user_id"]
call("fleet/approve",dict(key,approved=False,reason="Dossier incomplet"))
assert call("fleet")["vehicles"][0]["paramedic_user_id"] is None
call("fleet/deleteProfile",key,expected=409)
call("fleet/deleteProfile",dict(key,version=key["version"]+1))
assert any(x["id"]==agent["user_id"] for x in call("fleet")["accounts"])
assert all(x["id"]!=agent["id"] for x in call("fleet")["profiles"])
call("fleet/archive",dict(id=vid,version=4))
call("fleet/team",dict(crew,id=tid,version=0))
vid=call("fleet/vehicle",dict(v,registration="Z"+run,teamId=tid))["id"]
assert next(x for x in call("fleet")["vehicles"] if x["id"]==vid)["team_id"]==tid
call("fleet/deleteTeam",dict(id=tid,version=1,ambulanceId=vid+1),expected=409)
call("fleet/deleteTeam",dict(id=tid,version=1,ambulanceId=vid),user=4,expected=403)
call("fleet/deleteTeam",dict(id=tid,version=1,ambulanceId=vid))
snapshot=call("fleet")
assert next(x for x in snapshot["vehicles"] if x["id"]==vid)["team_id"] is None
assert not any(t["id"]==tid for t in snapshot["teams"])
assert any(m["completed_at"] and m["plate_number"] for m in snapshot["missions"])
call("fleet/archive",dict(id=vid,version=1))
driver=dict(name="Nour",professionalId="DRV"+run,qualification="Secours",approved=True)
call("fleet/createDriver",driver,user=4,expected=403)
pid=call("fleet/createDriver",driver)["id"]
call("fleet/createDriver",driver,expected=409)
call("fleet/profile",dict(driver,id=pid,version=0,name="Nour B"))
entry=next(x for x in call("fleet")["profiles"] if x["id"]==pid)
assert entry["full_name"]=="Nour B" and entry["approved"]==1 and entry["local_driver"]==1
call("fleet/deleteProfile",dict(id=pid,version=1))
assert not any(x["id"]==pid for x in call("fleet")["profiles"])
vid=call("fleet/vehicle",dict(v,registration="L"+run))["id"]
def record(version,kind,**fields):
    return dict(id=vid,version=version,kind=kind,**fields)
first=record(0,"reading",odometer=1500,fuelLevel=55)
call("fleet/logbook",first,user=4,expected=403)
call("fleet/logbook",first)
call("fleet/logbook",first,expected=409)
call("fleet/logbook",record(1,"reading",odometer=1499),expected=409)
fill=record(1,"fuel",odometer=1600,litres=25.35,amount=55.111,fuelLevel=100)
call("fleet/logbook",dict(fill,fuelLevel=101),expected=400)
call("fleet/logbook",dict(fill,litres=-1),expected=400)
call("fleet/logbook",fill)
call("fleet/logbook",record(2,"insurance"),expected=400)
for i,kind in enumerate(["oil","service","insurance","inspection"],2):
    call("fleet/logbook",record(i,kind,dueDate="2027-01-10",dueKm=2500,referenceNo="Police"))
entries=[x for x in call("fleet")["logbook"] if x["ambulance_id"]==vid]
assert len(entries)==6 and entries[0]["due_date"]=="2027-01-10" and entries[3]["due_km"]==2500
assert entries[4]["amount"]==55.111 and entries[4]["fuel_level"]==100
call("fleet/logbook",record(6,"reading",undoId=entries[-1]["id"]),expected=409)
call("fleet/logbook",record(6,"fuel",undoId=entries[4]["id"]))
call("fleet/archive",dict(id=vid,version=7))
history=call("fleet/history/"+qr)
assert history["archived"]==1 and len(history["missions"])>=1
assert any(x["category"]=="equipment" for x in history["events"])
assert "address" not in str(history["missions"])
call("fleet/history/"+qr,user=5,expected=404)
print("OK: droits, affectation, versions, planning concurrent, missions, historique et archivage")
