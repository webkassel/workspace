export type TaskStatus = 'Offen' | 'Geplant' | 'In Arbeit' | 'In Review' | 'Blockiert' | 'Erledigt';
export type Task = { id:string; title:string; project:string; assignee:string; due:string; priority:'Niedrig'|'Mittel'|'Hoch'|'Kritisch'; status:TaskStatus };
export type Restaurant = { id:string; name:string; city:string; contact:string; stage:string; next:string };
export type Project = { id:string; name:string; description:string; progress:number; status:string; due:string };
