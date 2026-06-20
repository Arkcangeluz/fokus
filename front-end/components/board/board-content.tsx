"use client"

import { useEffect, useState } from "react"
import { useRouter, useParams } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { useWebSocket } from "@/lib/websocket-provider"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Plus, X, GripVertical, FolderKanban, Settings, ArrowUp, ArrowDown, Trash2, Archive, Paperclip, CheckSquare, Upload, User, MessageSquare, ListChecks } from "lucide-react"
import {
  DndContext,
  DragOverlay,
  closestCorners,
  pointerWithin,
  useSensors,
  useSensor,
  PointerSensor,
  KeyboardSensor,
  useDroppable,
} from "@dnd-kit/core"
import {
  SortableContext,
  verticalListSortingStrategy,
  useSortable,
} from "@dnd-kit/sortable"
import { CSS } from "@dnd-kit/utilities"

type Column = {
  _id: string
  name: string
  category: string
  item_count: number
  wip_limit?: number
  position: number
  project_id?: string
  entry_criteria?: string
  exit_criteria?: string
  is_backlog?: boolean
  color?: string
}

type ActivityEvent = {
  user_id: string
  user_name: string
  action: string
  from_column?: string
  to_column?: string
  detail?: string
  timestamp: string
}

type Follower = { user_id: string; user_name: string }
type Comment = { id: string; user_id: string; user_name: string; content: string; created_at: string }
type ChecklistItem = { id: string; text: string; checked: boolean }
type Attachment = { id: string; filename: string; url: string; uploaded_by: string; uploaded_by_name: string; uploaded_at: string }

type Task = {
  _id: string
  title: string
  description?: string
  priority: string
  service_class: string
  assigned_to?: string
  assigned_to_name?: string
  created_by_name?: string
  status: string
  column_id?: string
  labels?: string[]
  activity_log?: ActivityEvent[]
  followers?: Follower[]
  comments?: Comment[]
  checklist?: ChecklistItem[]
  attachments?: Attachment[]
  archived?: boolean
  due_date?: string
  todo_started_at?: string
  in_progress_started_at?: string
  done_at?: string
}

const SERVICE_CLASS_COLORS: Record<string, string> = {
  standard: "bg-blue-100 text-blue-700",
  fixed_date: "bg-amber-100 text-amber-700",
  expedite: "bg-red-100 text-red-700",
}

const PRIORITY_COLORS: Record<string, string> = {
  low: "text-gray-400",
  medium: "text-blue-500",
  high: "text-orange-500",
  critical: "text-red-500",
}

const PRIORITY_DOT_COLORS: Record<string, string> = {
  low: "bg-gray-400",
  medium: "bg-blue-500",
  high: "bg-orange-500",
  critical: "bg-red-500",
}

function SortableTask({ task, columnColor, onDetail }: { task: Task; columnColor?: string; onDetail: (t: Task) => void }) {
  const { t } = useTranslation()
  const { attributes, listeners, setNodeRef, transform, transition, isDragging } = useSortable({
    id: task._id,
    data: { type: "task", task },
  })
  const style = {
    transform: CSS.Transform.toString(transform),
    transition,
    opacity: isDragging ? 0.4 : 1,
  }
  const dotColor = PRIORITY_DOT_COLORS[task.priority] || PRIORITY_DOT_COLORS.medium
  const checkedCount = task.checklist?.filter((c) => c.checked).length || 0
  const totalChecklist = task.checklist?.length || 0
  const commentsCount = task.comments?.length || 0
  return (
    <div ref={setNodeRef} style={style} {...attributes} {...listeners} className="cursor-grab active:cursor-grabbing">
      <Card className="hover:shadow-md transition-shadow border-border/80" data-task={task._id} style={{ borderLeftColor: columnColor || "#6B7280", borderLeftWidth: "3px" }}>
        <CardContent className="p-2.5" onClick={() => onDetail(task)}>
          <div className="flex items-start gap-1.5">
            <GripVertical className="h-3.5 w-3.5 mt-1 text-muted-foreground/40 flex-shrink-0" />
            <div className="min-w-0 flex-1">
              <div className="flex items-center gap-1.5 mb-1.5 flex-wrap">
                <span className="inline-flex items-center gap-1 text-[10px] font-medium">
                  <span className={`w-1.5 h-1.5 rounded-full ${dotColor}`} />
                  <span className={PRIORITY_COLORS[task.priority] || PRIORITY_COLORS.medium}>
                    {task.priority === "critical" ? "Crit" : task.priority === "high" ? "High" : task.priority === "medium" ? "Med" : "Low"}
                  </span>
                </span>
                {task.service_class !== "standard" && (
                  <span className={`px-1 py-0.5 rounded text-[10px] font-medium ${SERVICE_CLASS_COLORS[task.service_class] || SERVICE_CLASS_COLORS.standard}`}>
                    {task.service_class === "expedite" ? "Expedite" : "Fixed"}
                  </span>
                )}
              </div>
              <p className="text-sm font-medium leading-snug">{task.title}</p>
              {task.labels && task.labels.length > 0 && (
                <div className="flex gap-1 mt-1.5 flex-wrap">
                  {task.labels.map((label, i) => (
                    <span key={i} className="px-1.5 py-0.5 rounded text-[10px] bg-purple-100 text-purple-700">{label}</span>
                  ))}
                </div>
              )}
              <div className="flex items-center gap-3 mt-2 text-[10px] text-muted-foreground">
                {task.assigned_to_name && (
                  <span className="flex items-center gap-1 truncate max-w-[100px]" title={task.assigned_to_name}>
                    <User className="h-3 w-3" />
                    {task.assigned_to_name}
                  </span>
                )}
                {totalChecklist > 0 && (
                  <span className="flex items-center gap-1">
                    <ListChecks className="h-3 w-3" />
                    {checkedCount}/{totalChecklist}
                  </span>
                )}
                {commentsCount > 0 && (
                  <span className="flex items-center gap-1">
                    <MessageSquare className="h-3 w-3" />
                    {commentsCount}
                  </span>
                )}
              </div>
            </div>
          </div>
        </CardContent>
      </Card>
    </div>
  )
}

function ColumnCard({ column, tasks, onDetail }: { column: Column; tasks: Task[]; onDetail: (t: Task) => void }) {
  const { t } = useTranslation()
  const { setNodeRef, isOver } = useDroppable({ id: column._id })
  const itemCount = tasks.length
  const isWipExceeded = column.wip_limit != null && itemCount > column.wip_limit
  const colColor = column.color || "#6B7280"
  return (
    <div ref={setNodeRef} className={`flex-shrink-0 w-72 flex flex-col rounded-xl border bg-card/80 backdrop-blur-sm shadow-sm transition-all ${isOver ? "ring-2 ring-primary/50 shadow-lg scale-[1.02]" : ""}`} data-column-category={column.category}>
      <div className="rounded-t-xl flex-shrink-0 px-3 py-2.5 flex items-center justify-between" style={{ background: `linear-gradient(135deg, ${colColor} 0%, ${colColor}dd 100%)` }}>
        <div className="min-w-0 text-white">
          <h3 className="font-semibold text-sm truncate">{column.name}</h3>
          {column.entry_criteria && <p className="text-[10px] text-white/70 truncate mt-0.5">{column.entry_criteria}</p>}
        </div>
        <span className={`text-xs px-2 py-0.5 rounded-full font-medium flex-shrink-0 ml-2 ${isWipExceeded ? "bg-red-500/30 text-red-100" : "bg-white/20 text-white"}`}>
          {itemCount}{column.wip_limit != null ? ` / ${column.wip_limit}` : ""}
        </span>
      </div>
      <div className="flex-1 space-y-1.5 p-2 overflow-y-auto min-h-[120px]">
        <SortableContext items={tasks.map((t) => t._id)} strategy={verticalListSortingStrategy}>
          {tasks.map((task) => <SortableTask key={task._id} task={task} columnColor={column.color} onDetail={onDetail} />)}
        </SortableContext>
        {tasks.length === 0 && (
          <div className="flex flex-col items-center justify-center py-10 text-center">
            <Plus className="h-6 w-6 text-muted-foreground/30 mb-2" />
            <p className="text-xs text-muted-foreground/50">{t("board.no_tasks")}</p>
          </div>
        )}
      </div>
    </div>
  )
}

const DEFAULT_COLUMNS = [
  { name: "Backlog", category: "backlog", position: 0, wip_limit: null, is_backlog: true, color: "#6B7280" },
  { name: "To Do", category: "todo", position: 1, wip_limit: 5, is_backlog: false, color: "#3B82F6" },
  { name: "In Progress", category: "in_progress", position: 2, wip_limit: 3, is_backlog: false, color: "#F59E0B" },
  { name: "Review", category: "review", position: 3, wip_limit: 3, is_backlog: false, color: "#8B5CF6" },
  { name: "Done", category: "done", position: 4, wip_limit: null, is_backlog: false, color: "#10B981" },
]

export default function BoardContent({ workspaceId, projectId }: { workspaceId: string; projectId: string }) {
  const { t } = useTranslation()
  const router = useRouter()
  const [columns, setColumns] = useState<Column[]>([])
  const [tasks, setTasks] = useState<Task[]>([])
  const [members, setMembers] = useState<{ user_id: string; full_name?: string; email: string }[]>([])
  const [loading, setLoading] = useState(true)
  const [hasNoColumns, setHasNoColumns] = useState(false)
  const [seeding, setSeeding] = useState(false)
  const [isModalOpen, setIsModalOpen] = useState(false)
  const [activeTask, setActiveTask] = useState<Task | null>(null)
  const [newTask, setNewTask] = useState({ title: "", description: "", priority: "medium", column_id: "", service_class: "standard", due_date: "" })
  const [detailTask, setDetailTask] = useState<Task | null>(null)
  const [configOpen, setConfigOpen] = useState(false)
  const [editingName, setEditingName] = useState<Record<string, string>>({})
  const [editingCategory, setEditingCategory] = useState<Record<string, string>>({})
  const [editingWip, setEditingWip] = useState<Record<string, string>>({})
  const [editingEntry, setEditingEntry] = useState<Record<string, string>>({})
  const [editingExit, setEditingExit] = useState<Record<string, string>>({})
  const [savingColId, setSavingColId] = useState<string | null>(null)
  const [deletingColId, setDeletingColId] = useState<string | null>(null)
  const [newColName, setNewColName] = useState("")
  const [newColCategory, setNewColCategory] = useState("todo")
  const [newColWip, setNewColWip] = useState("")
  const [newColColor, setNewColColor] = useState("#3B82F6")
  const [editingColor, setEditingColor] = useState<Record<string, string>>({})
  const [editingTitle, setEditingTitle] = useState(false)
  const [editingDesc, setEditingDesc] = useState(false)
  const [newComment, setNewComment] = useState("")
  const [showActivityLog, setShowActivityLog] = useState(false)
  const [newChecklistText, setNewChecklistText] = useState("")
  const [uploading, setUploading] = useState(false)
  const [archiveConfirm, setArchiveConfirm] = useState<string | null>(null)
  const [projectName, setProjectName] = useState("")
  const id = workspaceId
  const selectedProjectId = projectId

  const sensors = useSensors(
    useSensor(PointerSensor, { activationConstraint: { distance: 5 } }),
    useSensor(KeyboardSensor)
  )

  const loadTasks = async (pid: string) => {
    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${pid}/tasks`)
    setTasks(tRes.data)
  }

  useEffect(() => {
    (async () => {
      const [colRes, projRes, memRes] = await Promise.all([
        api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`),
        api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}`),
        api.get(`/api/v1/workspaces/${id}/members`),
      ])
      setColumns(colRes.data)
      setProjectName(projRes.data.name || "")
      // Filter members to only project participants
      const participants = (projRes.data.participants || []) as { user_id: string; user_name: string }[]
      const allMembers: { user_id: string; full_name?: string; email: string }[] = memRes.data
      if (participants.length > 0) {
        const participantIds = new Set(participants.map((p: any) => p.user_id))
        setMembers(allMembers.filter((m) => participantIds.has(m.user_id)))
      } else {
        setMembers(allMembers)
      }

      if (colRes.data.length === 0) {
        setHasNoColumns(true)
        setLoading(false)
        return
      }

      const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
      setTasks(tRes.data)
      setLoading(false)
    })()
  }, [id, selectedProjectId])

  const { lastEvent } = useWebSocket()

  useEffect(() => {
    if (!lastEvent) return
    if (lastEvent.project_id && lastEvent.project_id !== selectedProjectId) return
    if (lastEvent.type === "task_event") {
      loadTasks(selectedProjectId)
    } else if (lastEvent.type === "column_event") {
      (async () => {
        const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`)
        setColumns(colRes.data)
      })()
    }
  }, [lastEvent])

  const seedColumns = async () => {
    setSeeding(true)
    for (const col of DEFAULT_COLUMNS) {
      await api.post(`/api/v1/workspaces/${id}/columns`, { ...col, project_id: selectedProjectId })
    }
    setHasNoColumns(false)
    setSeeding(false)
    const [tRes, colRes] = await Promise.all([
      api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`),
      api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`),
    ])
    setTasks(tRes.data)
    setColumns(colRes.data)
  }

  const getTaskById = (taskId: string) => tasks.find((t) => t._id === taskId)
  const getTasksByColumn = (colId: string) => tasks.filter((t) => t.column_id === colId)

  const handleDragStart = (event: any) => {
    const { active } = event
    setActiveTask(getTaskById(active.id) || null)
  }

  const handleDragEnd = async (event: any) => {
    setActiveTask(null)
    const { active, over } = event
    if (!over || !selectedProjectId) return
    const taskId = active.id as string
    const task = getTaskById(taskId)
    if (!task) return
    const overId = over.id as string
    const overColumn = columns.find((c) => c._id === overId)
    const overTask = getTaskById(overId)
    let targetColumnId: string | null = null
    if (overColumn) targetColumnId = overColumn._id
    else if (overTask) targetColumnId = overTask.column_id || null
    if (!targetColumnId || targetColumnId === task.column_id) return
    const targetCol = columns.find((c) => c._id === targetColumnId)
    const targetTasks = getTasksByColumn(targetColumnId)
    if (targetCol?.wip_limit && targetTasks.length >= targetCol.wip_limit) return
    try {
      await api.patch(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${taskId}/move`, { column_id: targetColumnId })
      setTasks((prev) => prev.map((t) => (t._id === taskId ? { ...t, column_id: targetColumnId! } : t)))
    } catch { }
  }

  const openModal = () => {
    setNewTask({ title: "", description: "", priority: "medium", column_id: columns[0]?._id || "", service_class: "standard", due_date: "" })
    setIsModalOpen(true)
  }

  const createTask = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!selectedProjectId) return
    await api.post(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`, {
      title: newTask.title,
      description: newTask.description || undefined,
      priority: newTask.priority,
      service_class: newTask.service_class,
      column_id: newTask.column_id || columns[0]?._id || undefined,
      status: newTask.column_id ? undefined : "backlog",
      due_date: newTask.due_date ? new Date(newTask.due_date).toISOString() : undefined,
    })
    setIsModalOpen(false)
    await loadTasks(selectedProjectId)
  }

  const customCollisionDetection = (args: any) => {
    const pointerCollisions = pointerWithin(args)
    if (pointerCollisions.length > 0) return pointerCollisions
    return closestCorners(args)
  }

  if (loading) return <div className="p-8 text-center text-muted-foreground">{t("board.loading")}</div>

  if (hasNoColumns) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[60vh] text-center gap-4">
        <h2 className="text-xl font-semibold">{t("board.title")}</h2>
        <p className="text-muted-foreground max-w-md">{t("board.no_columns_desc")}</p>
        <div className="text-left text-sm text-muted-foreground space-y-1 mb-2">
          <p>{t("board.default_columns_list")}</p>
          <p>{t("board.wip_limits_list")}</p>
        </div>
        <Button onClick={seedColumns} disabled={seeding}>{seeding ? t("board.creating") : t("board.create_default_columns")}</Button>
      </div>
    )
  }

  return (
    <div className="h-full flex flex-col">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-4 flex-shrink-0">
        <div>
          <h1 className="text-2xl md:text-3xl font-bold">{t("board.title")}</h1>
          {projectName && <p className="text-sm text-muted-foreground mt-0.5 flex items-center gap-1"><FolderKanban className="h-3.5 w-3.5" /> {projectName}</p>}
          <p className="text-muted-foreground mt-1">{t("board.subtitle")}</p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="icon" onClick={() => { setConfigOpen(true); setEditingName({}); setEditingCategory({}); setEditingWip({}); setEditingEntry({}); setEditingExit({}); setEditingColor({}); setNewColName(""); setNewColCategory("todo"); setNewColWip(""); setNewColColor("#3B82F6") }}>
            <Settings className="h-4 w-4" />
          </Button>
          <Button onClick={openModal}><Plus className="h-4 w-4 mr-2" /> {t("board.add_task")}</Button>
        </div>
      </div>

      <DndContext sensors={sensors} collisionDetection={customCollisionDetection} onDragStart={handleDragStart} onDragEnd={handleDragEnd}>
        <div className="flex gap-4 overflow-x-auto p-[10px] flex-1 min-h-0 w-full">
          {columns.map((col) => <ColumnCard key={col._id} column={col} tasks={getTasksByColumn(col._id)} onDetail={(t) => setDetailTask(t)} />)}
        </div>
        <DragOverlay>
          {activeTask && (
            <div className="bg-card border rounded-lg shadow-xl px-3 py-2" style={{ width: "288px" }}>
              <p className="text-sm font-medium">{activeTask.title}</p>
            </div>
          )}
        </DragOverlay>
      </DndContext>

      {/* Detail modal, config modal, add task modal — keep all modals */}
      {detailTask && (
        <div className="fixed inset-0 z-50 flex items-start justify-center bg-black/50 p-4 pt-8 md:pt-16 overflow-y-auto">
          <Card className="w-full max-w-xl">
            <CardHeader className="flex flex-row items-center justify-between">
              {editingTitle ? (
                <Input value={detailTask.title} onChange={(e) => setDetailTask({ ...detailTask, title: e.target.value })} className="text-lg font-bold h-9" />
              ) : (
                <CardTitle className="text-lg">{detailTask.title}</CardTitle>
              )}
              <div className="flex items-center gap-1">
                <Button variant="ghost" size="icon" onClick={() => setEditingTitle(!editingTitle)}>
                  <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z" /></svg>
                </Button>
                <Button variant="ghost" size="icon" onClick={() => setDetailTask(null)}><X className="h-4 w-4" /></Button>
              </div>
            </CardHeader>
            <CardContent className="space-y-4 max-h-[70vh] overflow-y-auto">
              {detailTask.description ? (
                editingDesc ? (
                  <textarea value={detailTask.description} onChange={(e) => setDetailTask({ ...detailTask, description: e.target.value })} className="flex h-20 w-full rounded-md border border-input bg-background px-3 py-2 text-sm" />
                ) : (
                  <p className="text-sm text-muted-foreground cursor-pointer" onClick={() => setEditingDesc(true)}>{detailTask.description}</p>
                )
              ) : (
                <Button variant="ghost" size="sm" className="text-xs" onClick={() => setEditingDesc(true)}>+ Add description</Button>
              )}
              <div className="flex flex-wrap gap-2">
                <select value={detailTask.priority} onChange={(e) => setDetailTask({ ...detailTask, priority: e.target.value })} className={`text-xs px-2 py-1 rounded font-medium border ${PRIORITY_COLORS[detailTask.priority] || PRIORITY_COLORS.medium}`}>
                  <option value="low">{t("board.priority_low")}</option>
                  <option value="medium">{t("board.priority_medium")}</option>
                  <option value="high">{t("board.priority_high")}</option>
                  <option value="critical">{t("board.priority_critical")}</option>
                </select>
                <select value={detailTask.service_class} onChange={(e) => setDetailTask({ ...detailTask, service_class: e.target.value })} className={`text-xs px-2 py-1 rounded font-medium border ${SERVICE_CLASS_COLORS[detailTask.service_class] || SERVICE_CLASS_COLORS.standard}`}>
                  <option value="standard">{t("board.service_class_standard")}</option>
                  <option value="fixed_date">{t("board.service_class_fixed_date")}</option>
                  <option value="expedite">{t("board.service_class_expedite")}</option>
                </select>
              </div>
              {(editingTitle || editingDesc) && (
                <Button size="sm" onClick={async () => {
                  await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { title: detailTask.title, description: detailTask.description || null, priority: detailTask.priority, service_class: detailTask.service_class })
                  const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                  setTasks(tRes.data); setEditingTitle(false); setEditingDesc(false)
                }}>{t("common.save")}</Button>
              )}

              {/* Due date */}
              <div className="space-y-1.5">
                <label className="text-xs font-medium">{t("board.due_date")}</label>
                <input
                  type="date"
                  value={detailTask.due_date ? detailTask.due_date.slice(0, 10) : ""}
                  onChange={async (e) => {
                    const val = e.target.value ? new Date(e.target.value).toISOString() : null
                    await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { due_date: val })
                    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                    setTasks(tRes.data)
                    setDetailTask((p) => p ? { ...p, due_date: val || undefined } : null)
                  }}
                  className="flex h-9 w-full rounded-md border border-input bg-background px-3 text-sm"
                />
              </div>

              {/* Tracked dates */}
              {(detailTask.todo_started_at || detailTask.in_progress_started_at || detailTask.done_at) && (
                <div className="space-y-1 text-xs text-muted-foreground">
                  {detailTask.todo_started_at && <p>{t("board.todo_started")}: {new Date(detailTask.todo_started_at).toLocaleString()}</p>}
                  {detailTask.in_progress_started_at && <p>{t("board.in_progress_started")}: {new Date(detailTask.in_progress_started_at).toLocaleString()}</p>}
                  {detailTask.done_at && <p>{t("board.done_at")}: {new Date(detailTask.done_at).toLocaleString()}</p>}
                </div>
              )}

              {/* Checklist */}
              <div className="space-y-1.5">
                <div className="flex items-center justify-between">
                  <label className="text-xs font-medium flex items-center gap-1"><CheckSquare className="h-3 w-3" /> Checklist</label>
                  {(detailTask.checklist || []).length > 0 && (
                    <span className="text-[10px] text-muted-foreground">
                      {detailTask.checklist!.filter((i) => i.checked).length}/{detailTask.checklist!.length}
                    </span>
                  )}
                </div>
                {(detailTask.checklist || []).length > 0 && (
                  <div className="w-full h-1.5 bg-muted rounded-full overflow-hidden mb-2">
                    <div className="h-full bg-primary rounded-full transition-all" style={{ width: `${Math.round((detailTask.checklist!.filter((i) => i.checked).length / detailTask.checklist!.length) * 100)}%` }} />
                  </div>
                )}
                <div className="space-y-1 max-h-36 overflow-y-auto">
                  {(detailTask.checklist || []).map((item) => (
                    <label key={item.id} className="flex items-center gap-2 text-sm cursor-pointer hover:bg-accent/30 rounded px-1 py-0.5">
                      <input type="checkbox" checked={item.checked} onChange={async (e) => {
                        const updated = (detailTask.checklist || []).map((i) => i.id === item.id ? { ...i, checked: e.target.checked } : i)
                        const res = await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { checklist: updated })
                        setDetailTask(res.data)
                        const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                      }} className="h-3.5 w-3.5" />
                      <span className={item.checked ? "line-through text-muted-foreground" : ""}>{item.text}</span>
                      <button className="ml-auto text-muted-foreground hover:text-destructive text-xs" onClick={async () => {
                        const updated = (detailTask.checklist || []).filter((i) => i.id !== item.id)
                        const res = await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { checklist: updated })
                        setDetailTask(res.data)
                        const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                      }}>×</button>
                    </label>
                  ))}
                </div>
                <div className="flex gap-2">
                  <Input value={newChecklistText} onChange={(e) => setNewChecklistText(e.target.value)} placeholder="+ Add checklist item" className="h-8 text-sm" onKeyDown={async (e) => {
                    if (e.key === "Enter" && newChecklistText.trim()) {
                      const newItem = { id: Math.random().toString(36).slice(2), text: newChecklistText.trim(), checked: false }
                      const updated = [...(detailTask.checklist || []), newItem]
                      const res = await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { checklist: updated })
                      setDetailTask(res.data); setNewChecklistText("")
                      const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                    }
                  }} />
                </div>
              </div>

              {/* Attachments */}
              <div className="space-y-1.5">
                <label className="text-xs font-medium flex items-center gap-1"><Paperclip className="h-3 w-3" /> Attachments</label>
                {(detailTask.attachments || []).length > 0 && (
                  <div className="space-y-1 max-h-32 overflow-y-auto">
                    {(detailTask.attachments || []).map((att) => (
                      <div key={att.id} className="flex items-center gap-2 text-sm bg-muted/30 rounded px-2 py-1">
                        <Paperclip className="h-3 w-3 text-muted-foreground flex-shrink-0" />
                        <a href={att.url} target="_blank" rel="noopener noreferrer" className="truncate text-primary hover:underline flex-1">{att.filename}</a>
                        <span className="text-[10px] text-muted-foreground flex-shrink-0">{att.uploaded_by_name}</span>
                        <button className="text-muted-foreground hover:text-destructive text-xs flex-shrink-0" onClick={async () => {
                          await api.delete(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}/attachments/${att.id}`)
                          const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                          setTasks(tRes.data)
                          setDetailTask((p) => p ? { ...p, attachments: (p.attachments || []).filter((a) => a.id !== att.id) } : null)
                        }}>×</button>
                      </div>
                    ))}
                  </div>
                )}
                <div className="flex gap-2">
                  <Button variant="outline" size="sm" className="text-xs" disabled={uploading} onClick={() => document.getElementById("file-upload-input")?.click()}>
                    <Upload className="h-3 w-3 mr-1" /> {uploading ? "Uploading..." : "Upload file"}
                  </Button>
                  <input id="file-upload-input" type="file" className="hidden" onChange={async (e) => {
                    const file = e.target.files?.[0]; if (!file) return
                    setUploading(true)
                    const form = new FormData()
                    form.append("file", file)
                    const res = await api.post(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}/attachments`, form, { headers: { "Content-Type": "multipart/form-data" } })
                    setDetailTask(res.data)
                    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                    setUploading(false); e.target.value = ""
                  }} />
                </div>
              </div>

              <div className="space-y-1.5">
                <label className="text-xs font-medium">{t("board.assignee_label")}</label>
                <select value={detailTask.assigned_to || ""} onChange={async (e) => {
                  const uid = e.target.value; const m = members.find((x) => x.user_id === uid)
                  await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { assigned_to: uid || null, assigned_to_name: m ? (m.full_name || m.email) : null })
                  const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                  setTasks(tRes.data); setDetailTask((p) => p ? { ...p, assigned_to: uid || undefined, assigned_to_name: m ? (m.full_name || m.email) : undefined } : null)
                }} className="flex h-9 w-full rounded-md border border-input bg-background px-3 text-sm">
                  <option value="">{t("board.unassigned")}</option>
                  {members.map((m) => <option key={m.user_id} value={m.user_id}>{m.full_name || m.email}</option>)}
                </select>
              </div>
              <div className="space-y-1.5">
                <label className="text-xs font-medium">{t("board.followers")}</label>
                <div className="flex flex-wrap gap-1.5">
                  {(detailTask.followers || []).map((f) => (
                    <span key={f.user_id} className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs bg-blue-100 text-blue-700">
                      {f.user_name}
                      <button className="hover:text-red-500" onClick={async () => {
                        const updated = (detailTask.followers || []).filter((x) => x.user_id !== f.user_id)
                        await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { followers: updated })
                        const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                        setTasks(tRes.data); setDetailTask({ ...detailTask, followers: updated })
                      }}>×</button>
                    </span>
                  ))}
                  <select value="" onChange={async (e) => {
                    const uid = e.target.value; if (!uid) return
                    const m = members.find((x) => x.user_id === uid); const name = m ? (m.full_name || m.email) : uid
                    const updated = [...(detailTask.followers || []), { user_id: uid, user_name: name }]
                    await api.put(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}`, { followers: updated })
                    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`)
                    setTasks(tRes.data); setDetailTask({ ...detailTask, followers: updated })
                  }} className="h-7 text-xs rounded-md border border-input bg-background px-2">
                    <option value="">+ {t("board.add_follower")}</option>
                    {members.filter((m) => !(detailTask.followers || []).some((f) => f.user_id === m.user_id)).map((m) => <option key={m.user_id} value={m.user_id}>{m.full_name || m.email}</option>)}
                  </select>
                </div>
              </div>
              <div className="space-y-1.5">
                <label className="text-xs font-medium">{t("board.comments")}</label>
                <div className="max-h-48 overflow-y-auto space-y-2 rounded-md border p-2 mb-2">
                  {(detailTask.comments || []).length === 0 && <p className="text-xs text-muted-foreground">{t("board.no_comments")}</p>}
                  {(detailTask.comments || []).slice().reverse().map((c, i) => (
                    <div key={c.id || i} className="text-xs border-b pb-1.5 last:border-0">
                      <span className="font-medium text-foreground">{c.user_name}</span>
                      <p className="text-muted-foreground mt-0.5">{c.content}</p>
                      <span className="block text-[10px] text-muted-foreground/60">{new Date(c.created_at).toLocaleString()}</span>
                    </div>
                  ))}
                </div>
                <div className="flex gap-2">
                  <Input value={newComment} onChange={(e) => setNewComment(e.target.value)} placeholder={t("board.comment_placeholder")} className="h-9 text-sm" onKeyDown={async (e) => {
                    if (e.key === "Enter" && newComment.trim()) {
                      const res = await api.post(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}/comments`, { content: newComment.trim() })
                      setDetailTask(res.data); setNewComment("")
                      const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                    }
                  }} />
                  <Button size="sm" disabled={!newComment.trim()} onClick={async () => {
                    const res = await api.post(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}/comments`, { content: newComment.trim() })
                    setDetailTask(res.data); setNewComment("")
                    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                  }}>{t("board.send")}</Button>
                </div>
              </div>
              {showActivityLog && (
                <div className="space-y-1.5">
                  <div className="max-h-36 overflow-y-auto space-y-1.5 rounded-md border p-2">
                    {(detailTask.activity_log || []).length === 0 && <p className="text-xs text-muted-foreground">{t("board.no_activity")}</p>}
                    {(detailTask.activity_log || []).slice().reverse().map((ev, i) => (
                      <div key={i} className="text-xs text-muted-foreground border-b pb-1 last:border-0">
                        <span className="font-medium text-foreground">{ev.user_name}</span>
                        {ev.action === "created" && ` ${t("board.created_task")}`}
                        {ev.action === "moved" && ` ${t("board.moved_from_to", { from: ev.from_column || "?", to: ev.to_column || "?" })}`}
                        {ev.action === "assigned" && ` ${t("board.assigned_to_detail", { detail: ev.detail || "" })}`}
                        {ev.action === "completed" && ` ${t("board.completed_task")}`}
                        <span className="block text-[10px] text-muted-foreground/60">{new Date(ev.timestamp).toLocaleString()}</span>
                      </div>
                    ))}
                  </div>
                </div>
              )}
              <Button variant="ghost" size="sm" className="text-xs" onClick={() => setShowActivityLog(!showActivityLog)}>
                {showActivityLog ? t("board.hide_activity") : t("board.show_activity")}
              </Button>

              {/* Archive */}
              {archiveConfirm === detailTask._id ? (
                <div className="flex items-center gap-2 p-3 rounded-lg border border-destructive/30 bg-destructive/5">
                  <p className="text-xs text-destructive flex-1">This task will be archived and will no longer appear on the board.</p>
                  <Button size="sm" variant="destructive" onClick={async () => {
                    await api.patch(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks/${detailTask._id}/archive`)
                    setDetailTask(null); setArchiveConfirm(null)
                    const tRes = await api.get(`/api/v1/workspaces/${id}/projects/${selectedProjectId}/tasks`); setTasks(tRes.data)
                  }}>Archive</Button>
                  <Button size="sm" variant="ghost" onClick={() => setArchiveConfirm(null)}>Cancel</Button>
                </div>
              ) : (
                <Button variant="ghost" size="sm" className="text-xs text-destructive hover:text-destructive" onClick={() => setArchiveConfirm(detailTask._id)}>
                  <Archive className="h-3 w-3 mr-1" /> Archive
                </Button>
              )}
            </CardContent>
          </Card>
        </div>
      )}

      {configOpen && (
        <div className="fixed inset-0 z-50 flex items-start justify-center bg-black/50 p-4 pt-8 md:pt-16 overflow-y-auto">
          <Card className="w-full max-w-2xl">
            <CardHeader className="flex flex-row items-center justify-between">
              <CardTitle>{t("board.column_config_title")}</CardTitle>
              <Button variant="ghost" size="icon" onClick={() => setConfigOpen(false)}><X className="h-4 w-4" /></Button>
            </CardHeader>
            <CardContent className="space-y-3">
              {[...columns].sort((a, b) => a.position - b.position).map((col, idx) => (
                <div key={col._id} className="border rounded-lg p-3 space-y-2">
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1">
                      <Button variant="ghost" size="icon" className="h-7 w-7" title={t("board.column_move_up")} disabled={idx === 0} onClick={async () => {
                        const prev = [...columns].sort((a, b) => a.position - b.position)[idx - 1]
                        if (!prev) return
                        await Promise.all([
                          api.put(`/api/v1/workspaces/${id}/columns/${col._id}`, { position: prev.position }),
                          api.put(`/api/v1/workspaces/${id}/columns/${prev._id}`, { position: col.position }),
                        ])
                        const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`); setColumns(colRes.data)
                      }}><ArrowUp className="h-3.5 w-3.5" /></Button>
                      <Button variant="ghost" size="icon" className="h-7 w-7" title={t("board.column_move_down")} disabled={idx === columns.length - 1} onClick={async () => {
                        const next = [...columns].sort((a, b) => a.position - b.position)[idx + 1]
                        if (!next) return
                        await Promise.all([
                          api.put(`/api/v1/workspaces/${id}/columns/${col._id}`, { position: next.position }),
                          api.put(`/api/v1/workspaces/${id}/columns/${next._id}`, { position: col.position }),
                        ])
                        const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`); setColumns(colRes.data)
                      }}><ArrowDown className="h-3.5 w-3.5" /></Button>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="text-xs text-muted-foreground">#{idx + 1}</span>
                      {deletingColId === col._id ? (
                        <div className="flex gap-1">
                          <Button size="sm" variant="destructive" onClick={async () => {
                            await api.delete(`/api/v1/workspaces/${id}/columns/${col._id}`); setDeletingColId(null)
                            const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`); setColumns(colRes.data)
                          }}>{t("board.column_delete")}</Button>
                          <Button size="sm" variant="ghost" onClick={() => setDeletingColId(null)}>{t("board.cancel")}</Button>
                        </div>
                      ) : (
                        <Button variant="ghost" size="icon" className="h-7 w-7 text-destructive" onClick={() => setDeletingColId(col._id)} title={t("board.column_delete")}><Trash2 className="h-3.5 w-3.5" /></Button>
                      )}
                    </div>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    <div><label className="text-xs font-medium">{t("board.column_name")}</label><Input value={editingName[col._id] ?? col.name} onChange={(e) => setEditingName({ ...editingName, [col._id]: e.target.value })} className="h-8 text-sm" /></div>
                    <div><label className="text-xs font-medium">{t("board.column_category")}</label><select value={editingCategory[col._id] ?? col.category} onChange={(e) => setEditingCategory({ ...editingCategory, [col._id]: e.target.value })} className="flex h-8 w-full rounded-md border border-input bg-background px-2 text-sm"><option value="backlog">Backlog</option><option value="todo">To Do</option><option value="in_progress">In Progress</option><option value="review">Review</option><option value="done">Done</option></select></div>
                    <div><label className="text-xs font-medium">{t("board.column_wip")}</label><Input value={editingWip[col._id] ?? (col.wip_limit != null ? String(col.wip_limit) : "")} onChange={(e) => setEditingWip({ ...editingWip, [col._id]: e.target.value })} placeholder="∞" className="h-8 text-sm" type="number" min="0" /></div>
                    <div><label className="text-xs font-medium">{t("board.column_entry")}</label><Input value={editingEntry[col._id] ?? col.entry_criteria ?? ""} onChange={(e) => setEditingEntry({ ...editingEntry, [col._id]: e.target.value })} className="h-8 text-sm" /></div>
                    <div className="sm:col-span-2"><label className="text-xs font-medium">{t("board.column_exit")}</label><Input value={editingExit[col._id] ?? col.exit_criteria ?? ""} onChange={(e) => setEditingExit({ ...editingExit, [col._id]: e.target.value })} className="h-8 text-sm" /></div>
                    <div><label className="text-xs font-medium">{t("board.column_color")}</label><input type="color" value={editingColor[col._id] ?? col.color ?? "#6B7280"} onChange={(e) => setEditingColor({ ...editingColor, [col._id]: e.target.value })} className="h-8 w-full rounded-md border border-input bg-background px-1 cursor-pointer" /></div>
                  </div>
                  <div className="flex justify-end">
                    <Button size="sm" disabled={savingColId === col._id} onClick={async () => {
                      setSavingColId(col._id)
                      const payload: Record<string, any> = {}
                      if (editingName[col._id] !== undefined) payload.name = editingName[col._id]
                      if (editingCategory[col._id] !== undefined) payload.category = editingCategory[col._id]
                      if (editingWip[col._id] !== undefined) payload.wip_limit = editingWip[col._id] === "" ? null : parseInt(editingWip[col._id])
                      if (editingEntry[col._id] !== undefined) payload.entry_criteria = editingEntry[col._id] || null
                      if (editingExit[col._id] !== undefined) payload.exit_criteria = editingExit[col._id] || null
                      if (editingColor[col._id] !== undefined) payload.color = editingColor[col._id]
                      if (Object.keys(payload).length > 0) await api.put(`/api/v1/workspaces/${id}/columns/${col._id}`, payload)
                      const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`); setColumns(colRes.data); setSavingColId(null)
                      const { [col._id]: _, ...restName } = editingName; const { [col._id]: __, ...restCat } = editingCategory; const { [col._id]: ___, ...restWip } = editingWip; const { [col._id]: ____, ...restEntry } = editingEntry; const { [col._id]: _____, ...restExit } = editingExit; const { [col._id]: ______, ...restColor } = editingColor
                      setEditingName(restName); setEditingCategory(restCat); setEditingWip(restWip); setEditingEntry(restEntry); setEditingExit(restExit); setEditingColor(restColor)
                    }}>{savingColId === col._id ? t("board.column_saving") : t("board.column_save")}</Button>
                  </div>
                </div>
              ))}
              <div className="border rounded-lg p-3 space-y-2">
                <p className="text-xs font-medium">{t("board.column_add")}</p>
                <div className="flex gap-2 flex-wrap">
                  <Input value={newColName} onChange={(e) => setNewColName(e.target.value)} placeholder={t("board.column_name")} className="h-8 text-sm flex-1 min-w-[140px]" />
                  <select value={newColCategory} onChange={(e) => setNewColCategory(e.target.value)} className="flex h-8 rounded-md border border-input bg-background px-2 text-sm"><option value="backlog">Backlog</option><option value="todo">To Do</option><option value="in_progress">In Progress</option><option value="review">Review</option><option value="done">Done</option></select>
                  <Input value={newColWip} onChange={(e) => setNewColWip(e.target.value)} placeholder={t("board.column_wip")} className="h-8 text-sm w-20" type="number" min="0" />
                  <input type="color" value={newColColor} onChange={(e) => setNewColColor(e.target.value)} className="h-8 w-10 rounded-md border border-input bg-background px-0.5 cursor-pointer" title={t("board.column_color")} />
                  <Button size="sm" disabled={!newColName.trim()} onClick={async () => {
                    await api.post(`/api/v1/workspaces/${id}/columns`, { name: newColName.trim(), category: newColCategory, wip_limit: newColWip === "" ? null : parseInt(newColWip), position: columns.length, project_id: selectedProjectId, color: newColColor })
                    setNewColName(""); setNewColCategory("todo"); setNewColWip(""); setNewColColor("#3B82F6")
                    const colRes = await api.get(`/api/v1/workspaces/${id}/columns?project_id=${selectedProjectId}`); setColumns(colRes.data)
                  }}><Plus className="h-3.5 w-3.5 mr-1" /> {t("board.column_add")}</Button>
                </div>
              </div>
            </CardContent>
          </Card>
        </div>
      )}

      {isModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
          <Card className="w-full max-w-md">
            <CardHeader className="flex flex-row items-center justify-between">
              <CardTitle>{t("board.add_task")}</CardTitle>
              <Button variant="ghost" size="icon" onClick={() => setIsModalOpen(false)}><X className="h-4 w-4" /></Button>
            </CardHeader>
            <CardContent>
              <form onSubmit={createTask} className="space-y-4">
                <div className="space-y-2"><label className="text-sm font-medium">{t("board.title_label")}</label><Input value={newTask.title} onChange={(e) => setNewTask({ ...newTask, title: e.target.value })} required placeholder={t("board.title_placeholder")} /></div>
                <div className="space-y-2"><label className="text-sm font-medium">{t("board.description_label")}</label><textarea value={newTask.description} onChange={(e) => setNewTask({ ...newTask, description: e.target.value })} className="flex h-20 w-full rounded-md border border-input bg-background px-3 py-2 text-sm" placeholder={t("board.description_placeholder")} /></div>
                <div className="grid grid-cols-2 gap-4">
                  <div className="space-y-2"><label className="text-sm font-medium">{t("board.priority_label")}</label><select value={newTask.priority} onChange={(e) => setNewTask({ ...newTask, priority: e.target.value })} className="flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm"><option value="low">{t("board.priority_low")}</option><option value="medium">{t("board.priority_medium")}</option><option value="high">{t("board.priority_high")}</option><option value="critical">{t("board.priority_critical")}</option></select></div>
                  <div className="space-y-2"><label className="text-sm font-medium">{t("board.service_class_label")}</label><select value={newTask.service_class} onChange={(e) => setNewTask({ ...newTask, service_class: e.target.value })} className="flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm"><option value="standard">{t("board.service_class_standard")}</option><option value="fixed_date">{t("board.service_class_fixed_date")}</option><option value="expedite">{t("board.service_class_expedite")}</option></select></div>
                </div>
                <div className="space-y-2"><label className="text-sm font-medium">{t("board.column_label")}</label><select value={newTask.column_id} onChange={(e) => setNewTask({ ...newTask, column_id: e.target.value })} className="flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm">{columns.map((col) => <option key={col._id} value={col._id}>{col.name}</option>)}</select></div>
                <div className="space-y-2"><label className="text-sm font-medium">{t("board.due_date")}</label><input type="date" value={newTask.due_date} onChange={(e) => setNewTask({ ...newTask, due_date: e.target.value })} className="flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm" /></div>
                <Button type="submit" className="w-full">{t("board.add_task")}</Button>
              </form>
            </CardContent>
          </Card>
        </div>
      )}
    </div>
  )
}