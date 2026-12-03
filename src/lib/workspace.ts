import { supabase } from './backend';
import type { Project, Restaurant, Task, TaskStatus } from '../types';

const statusIn:Record<string,TaskStatus>={open:'Offen',planned:'Geplant',in_progress:'In Arbeit',in_review:'In Review',blocked:'Blockiert',done:'Erledigt'};
const statusOut:Record<TaskStatus,string>={Offen:'open',Geplant:'planned','In Arbeit':'in_progress','In Review':'in_review',Blockiert:'blocked',Erledigt:'done'};
const priorityIn:Record<string,Task['priority']>={low:'Niedrig',medium:'Mittel',high:'Hoch',critical:'Kritisch'};
const priorityOut:Record<Task['priority'],string>={Niedrig:'low',Mittel:'medium',Hoch:'high',Kritisch:'critical'};
const stages:Record<string,string>={research:'Recherche',new_lead:'Neuer Lead',outreach_planned:'Kontaktaufnahme geplant',contacted:'Erstkontakt hergestellt',awaiting_reply:'Rückmeldung ausstehend',meeting:'Gespräch vereinbart',demo:'Demo durchgeführt',offer:'Angebot versendet',negotiation:'Verhandlung',onboarding:'Onboarding',active:'Aktiv',lost:'Verloren'};
const stageOut=Object.fromEntries(Object.entries(stages).map(([k,v])=>[v,k]));
const projectOut:Record<string,string>={Planung:'planning',Aktiv:'active',Pausiert:'paused',Abgeschlossen:'completed',Abgebrochen:'cancelled'};
const projectIn=Object.fromEntries(Object.entries(projectOut).map(([k,v])=>[v,k]));
function ok<T>(r:{data:T|null;error:any}):T{if(r.error)throw r.error;if(r.data===null)throw new Error('Supabase hat keine Daten zurückgegeben.');return r.data}
function assertOk(r:{error:any}){if(r.error)throw r.error}
function memberName(email?:string){const username=email?.trim().toLowerCase().split('@')[0];if(username==='adinm218')return 'Adin';if(username==='benjamin')return 'Benjamin';return username||'Mitglied'}

export async function ensureWorkspace(user:{id:string;email?:string}){
 if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');
 const member=await supabase.from('organization_members').select('organization_id').eq('user_id',user.id).limit(1).maybeSingle();
 if(member.error)throw member.error;
 if(member.data){assertOk(await supabase.from('profiles').upsert({id:user.id,full_name:memberName(user.email)},{onConflict:'id'}));return member.data.organization_id as string}
 throw new Error('Dein Konto ist noch keinem Workspace zugeordnet. Lege den Workspace als erste Person an oder bitte den Admin um Einladung.');
}
export async function createWorkspaceForUser(user:{id:string;email?:string},name='AllICanEat'){
 if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');
 const result=await supabase.rpc('create_workspace_for_current_user',{workspace_name:name});
 const organizationId=ok(result) as string;
 assertOk(await supabase.from('profiles').upsert({id:user.id,full_name:memberName(user.email)},{onConflict:'id'}));
 return organizationId;
}

export async function loadWorkspace(organizationId:string):Promise<{tasks:Task[];projects:Project[];restaurants:Restaurant[]}> {
 if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');
 const [pr,tr,rr,fr]=await Promise.all([
  supabase.from('projects').select('*').eq('organization_id',organizationId).order('created_at',{ascending:false}),
  supabase.from('tasks').select('*').eq('organization_id',organizationId).order('created_at',{ascending:false}),
  supabase.from('restaurants').select('*').eq('organization_id',organizationId).is('archived_at',null).order('created_at',{ascending:false}),
  supabase.from('profiles').select('id,full_name')
 ]);
 const ps=ok(pr) as any[],ts=ok(tr) as any[],rs=ok(rr) as any[],fs=ok(fr) as any[];
 const names=new Map(fs.map(x=>[x.id,x.full_name]));const total=new Map<string,number>(),done=new Map<string,number>();
 for(const t of ts)if(t.project_id){total.set(t.project_id,(total.get(t.project_id)||0)+1);if(t.status==='done')done.set(t.project_id,(done.get(t.project_id)||0)+1)}
 return {
  projects:ps.map(p=>({id:p.id,name:p.name,description:p.description||'',progress:total.get(p.id)?Math.round((done.get(p.id)||0)*100/total.get(p.id)!):0,status:projectIn[p.status]||p.status,due:p.end_date||''})),
  tasks:ts.map(t=>({id:t.id,title:t.title,project:ps.find(p=>p.id===t.project_id)?.name||'',assignee:names.get(t.assignee_id)||'Nicht zugewiesen',due:t.due_at||'',priority:priorityIn[t.priority]||'Mittel',status:statusIn[t.status]||'Offen'})),
  restaurants:rs.map(r=>({id:r.id,name:r.name,city:r.city||'',contact:r.contact_name||'',stage:stages[r.stage]||r.stage,next:r.next_contact_at?.slice(0,10)||''}))
 };
}
export async function insertTask(orgId:string,userId:string,task:Task,projects:Project[]){
 if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');const projectId=projects.find(p=>p.name===task.project)?.id||null;
 let assigneeId=userId;if(task.assignee){const q=await supabase.from('profiles').select('id').eq('full_name',task.assignee).maybeSingle();if(q.data)assigneeId=q.data.id}
 return ok(await supabase.from('tasks').insert({organization_id:orgId,title:task.title,project_id:projectId,assignee_id:assigneeId,created_by:userId,due_at:task.due||null,priority:priorityOut[task.priority],status:statusOut[task.status]}).select('*').single());
}
export async function updateTaskStatus(id:string,status:TaskStatus){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('tasks').update({status:statusOut[status],completed_at:status==='Erledigt'?new Date().toISOString():null,updated_at:new Date().toISOString()}).eq('id',id))}
export async function removeTask(id:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('tasks').delete().eq('id',id))}
export async function insertProject(orgId:string,userId:string,p:Project){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');return ok(await supabase.from('projects').insert({organization_id:orgId,name:p.name,description:p.description,status:projectOut[p.status]||'planning',owner_id:userId,created_by:userId,end_date:p.due||null}).select('*').single())}
export async function removeProject(id:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('projects').delete().eq('id',id))}
export async function insertRestaurant(orgId:string,userId:string,r:Restaurant){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');return ok(await supabase.from('restaurants').insert({organization_id:orgId,name:r.name,city:r.city,contact_name:r.contact,stage:stageOut[r.stage]||'new_lead',next_contact_at:r.next?new Date(`${r.next}T12:00:00`).toISOString():null,owner_id:userId,created_by:userId}).select('*').single())}
export async function removeRestaurant(id:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('restaurants').delete().eq('id',id))}

export async function updateRestaurantStage(id:string,stage:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');const dbStage=stageOut[stage];if(!dbStage)throw new Error('Ung?ltiger Restaurantstatus.');assertOk(await supabase.from('restaurants').update({stage:dbStage,updated_at:new Date().toISOString()}).eq('id',id))}

export type RestaurantOnboardingTask={id:string;restaurantId:string;title:string;isComplete:boolean};
export async function loadOnboardingTasks(organizationId:string):Promise<RestaurantOnboardingTask[]>{if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');const rows=ok(await supabase.from('restaurant_onboarding_tasks').select('id,restaurant_id,title,is_complete').eq('organization_id',organizationId).order('sort_order').order('created_at')) as any[];return rows.map(r=>({id:r.id,restaurantId:r.restaurant_id,title:r.title,isComplete:r.is_complete}))}
export async function insertOnboardingTask(organizationId:string,restaurantId:string,userId:string,title:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('restaurant_onboarding_tasks').insert({organization_id:organizationId,restaurant_id:restaurantId,created_by:userId,title:title.trim()}))}
export async function setOnboardingTaskComplete(id:string,isComplete:boolean){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('restaurant_onboarding_tasks').update({is_complete:isComplete,updated_at:new Date().toISOString()}).eq('id',id))}
export async function removeOnboardingTask(id:string){if(!supabase)throw new Error('Supabase ist nicht konfiguriert.');assertOk(await supabase.from('restaurant_onboarding_tasks').delete().eq('id',id))}
