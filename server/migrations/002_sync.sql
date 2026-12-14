-- Whole app state pushed by each phone after every save.
create table device_state (
  device_id text primary key,
  key_hash text not null,
  state jsonb not null,
  action text,
  updated_at timestamptz not null default now()
);

-- One row per sync whose content changed: an action log.
create table device_events (
  id bigserial primary key,
  device_id text not null references device_state(device_id) on delete cascade,
  action text,
  at timestamptz not null default now()
);
create index device_events_device on device_events(device_id, at desc);

create view synced_gyms as
select s.device_id, g->>'id' as gym_id, g->>'name' as name, g->>'code' as code,
       g->>'area' as area, g->>'status' as status,
       g->'profile'->'text'->>'ownerName' as owner_name,
       g->'profile'->'text'->>'ownerPhone' as owner_phone,
       g as data, s.updated_at
from device_state s, jsonb_array_elements(coalesce(s.state->'gyms', '[]')) g;

create view synced_people as
select s.device_id, p->>'id' as person_id, p->>'gym' as gym_id, p->>'name' as name,
       p->>'phone' as phone, p->>'plan' as plan, p->>'due' as due,
       coalesce((p->>'ow')::boolean, false) as owner,
       coalesce((p->>'tr')::boolean, false) as trainer,
       p as data, s.updated_at
from device_state s, jsonb_array_elements(coalesce(s.state->'people', '[]')) p;
