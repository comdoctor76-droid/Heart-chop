import Foundation

struct SourceFile {
    let path: String
    let thought: String
    let body: String
}

/// 기술 구성 하나. body 안의 {E} {e} {es} {t} {T} {n} {N} {max} 는 Domain.fill 이 채운다.
struct Stack {
    let choice: String
    let setup: String
    let packages: [String]
    let files: [SourceFile]
    let test: String
    let fixPath: String
    let wrong: String
    let right: String
    let release: String

    static let all = [python, typescript, go]

    private static let schema = SourceFile(
        path: "db/001_{es}.sql",
        thought: "표부터 만든다. 잘못된 값은 코드보다 데이터베이스가 먼저 막게 하자.",
        body: #"""
        -- {es}: 핵심 데이터
        CREATE TABLE {es} (
            id          TEXT PRIMARY KEY,
            {t}  TEXT NOT NULL,
            {n}  REAL NOT NULL CHECK ({n} >= 0),
            created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
        );

        CREATE INDEX idx_{es}_{t} ON {es} ({t});
        CREATE INDEX idx_{es}_created ON {es} (created_at);
        """#)

    // MARK: Python

    static let python = Stack(
        choice: "빠르게 모양을 잡아야 하니 Python 으로 간다. 타입 힌트는 꼼꼼히 쓰자.",
        setup: "uv sync",
        packages: ["fastapi", "pydantic", "uvicorn", "httpx", "pytest", "anyio", "starlette", "aiosqlite", "ruff", "orjson"],
        files: [
            schema,
            SourceFile(path: "app/models.py",
                       thought: "{E} 하나가 무엇을 알아야 할까. {t}, {n}, 만든 시각이면 충분하다.",
                       body: #"""
                       from dataclasses import dataclass, field
                       from datetime import datetime, timezone
                       from uuid import uuid4

                       MAX_VALUE = {max}


                       class Invalid{E}(ValueError):
                           """규칙에 맞지 않는 값"""


                       @dataclass(frozen=True)
                       class {E}:
                           {t}: str
                           {n}: float
                           id: str = field(default_factory=lambda: uuid4().hex)
                           created_at: datetime = field(
                               default_factory=lambda: datetime.now(timezone.utc)
                           )

                           def __post_init__(self) -> None:
                               if not self.{t}.strip():
                                   raise Invalid{E}("{t} is required")
                               if self.{n} < 0:
                                   raise Invalid{E}("{n} must be positive")
                               if self.{n} >= MAX_VALUE:
                                   raise Invalid{E}("{n} is too large")
                       """#),
            SourceFile(path: "app/repository.py",
                       thought: "저장소는 따로 떼어 둔다. 나중에 데이터베이스를 바꿔도 나머지는 그대로여야 한다.",
                       body: #"""
                       import aiosqlite

                       from app.models import {E}


                       class {E}Repository:
                           def __init__(self, db: aiosqlite.Connection) -> None:
                               self._db = db

                           async def add(self, {e}: {E}) -> {E}:
                               await self._db.execute(
                                   "INSERT INTO {es} VALUES (?, ?, ?, ?)",
                                   ({e}.id, {e}.{t}, {e}.{n}, {e}.created_at),
                               )
                               await self._db.commit()
                               return {e}

                           async def get(self, id: str) -> {E} | None:
                               query = "SELECT {t}, {n}, id, created_at FROM {es} WHERE id = ?"
                               async with self._db.execute(query, (id,)) as cur:
                                   row = await cur.fetchone()
                               return {E}(*row) if row else None

                           async def recent(self, limit: int = 50) -> list[{E}]:
                               query = (
                                   "SELECT {t}, {n}, id, created_at FROM {es} "
                                   "ORDER BY created_at DESC LIMIT ?"
                               )
                               async with self._db.execute(query, (limit,)) as cur:
                                   return [{E}(*row) async for row in cur]
                       """#),
            SourceFile(path: "app/service.py",
                       thought: "이 서비스의 진짜 가치는 여기다. 평균에서 크게 벗어난 값을 찾아 먼저 알려준다.",
                       body: #"""
                       from collections import defaultdict
                       from statistics import mean, pstdev

                       from app.models import {E}


                       def summarize({es}: list[{E}]) -> dict[str, float]:
                           """{t} 별 {n} 평균"""
                           groups: dict[str, list[float]] = defaultdict(list)
                           for {e} in {es}:
                               groups[{e}.{t}].append({e}.{n})
                           return {key: mean(values) for key, values in groups.items()}


                       def outliers({es}: list[{E}], sigma: float = 2.0) -> list[{E}]:
                           """평균에서 sigma 배 이상 벗어난 항목"""
                           if len({es}) < 3:
                               return []
                           values = [{e}.{n} for {e} in {es}]
                           center, spread = mean(values), pstdev(values)
                           if spread == 0:
                               return []
                           return [
                               {e} for {e} in {es}
                               if abs({e}.{n} - center) / spread >= sigma
                           ]
                       """#),
            SourceFile(path: "app/api.py",
                       thought: "API 는 얇게. 입력을 확인하고 넘겨주는 일만 한다. 오류 문구는 사람이 읽을 수 있게.",
                       body: #"""
                       from fastapi import Depends, FastAPI, HTTPException
                       from pydantic import BaseModel

                       from app.deps import get_repository
                       from app.models import {E}, Invalid{E}
                       from app.repository import {E}Repository
                       from app.service import outliers, summarize

                       app = FastAPI(title="{E} API")


                       class {E}In(BaseModel):
                           {t}: str
                           {n}: float


                       @app.post("/{es}", status_code=201)
                       async def create(
                           body: {E}In,
                           repo: {E}Repository = Depends(get_repository),
                       ) -> {E}:
                           try:
                               return await repo.add({E}(body.{t}, body.{n}))
                           except Invalid{E} as error:
                               raise HTTPException(422, str(error)) from error


                       @app.get("/{es}/{id}")
                       async def read(id: str, repo=Depends(get_repository)) -> {E}:
                           if {e} := await repo.get(id):
                               return {e}
                           raise HTTPException(404, "{e} not found")


                       @app.get("/{es}")
                       async def report(repo=Depends(get_repository)) -> dict:
                           {es} = await repo.recent()
                           return {
                               "items": {es},
                               "summary": summarize({es}),
                               "alerts": outliers({es}),
                           }
                       """#),
            SourceFile(path: "tests/test_{e}.py",
                       thought: "잘 되는 경우보다 안 되어야 하는 경우를 더 촘촘히 확인하자.",
                       body: #"""
                       import pytest

                       from app.models import MAX_VALUE, {E}, Invalid{E}
                       from app.service import outliers, summarize


                       def make({n}: float = 1, {t}: str = "sample") -> {E}:
                           return {E}({t}={t}, {n}={n})


                       def test_{e}_accepts_upper_limit():
                           assert make(MAX_VALUE).{n} == MAX_VALUE


                       @pytest.mark.parametrize("value", [-1, MAX_VALUE + 1])
                       def test_{e}_rejects_out_of_range(value):
                           with pytest.raises(Invalid{E}):
                               make(value)


                       def test_{e}_rejects_empty():
                           with pytest.raises(Invalid{E}):
                               make({t}="   ")


                       def test_{e}_summary():
                           assert summarize([make(2), make(4)]) == {"sample": 3}


                       def test_{e}_outliers():
                           {es} = [make(1) for _ in range(20)] + [make(9)]
                           assert [{e}.{n} for {e} in outliers({es})] == [9]
                       """#),
        ],
        test: "pytest -q",
        fixPath: "app/models.py",
        wrong: "if self.{n} >= MAX_VALUE:",
        right: "if self.{n} > MAX_VALUE:",
        release: "docker build -t {e}-api .")

    // MARK: TypeScript

    static let typescript = Stack(
        choice: "화면까지 한 언어로 끝내고 싶다. TypeScript 로 서버와 화면을 같이 만들자.",
        setup: "npm install",
        packages: ["typescript", "react", "react-dom", "vite", "vitest", "hono", "zod", "drizzle-orm", "@types/node", "eslint"],
        files: [
            schema,
            SourceFile(path: "src/{e}.ts",
                       thought: "입력 규칙을 한곳에만 적는다. 서버와 화면이 같은 규칙을 보게 하자.",
                       body: #"""
                       import { randomUUID } from 'node:crypto';

                       export const MAX_VALUE = {max};

                       export interface {E} {
                         readonly id: string;
                         readonly {t}: string;
                         readonly {n}: number;
                         readonly createdAt: Date;
                       }

                       export type {E}Input = Pick<{E}, '{t}' | '{n}'>;

                       export class ValidationError extends Error {}

                       export function create{E}(input: {E}Input): {E} {
                         const {t} = input.{t}.trim();
                         if ({t} === '') {
                           throw new ValidationError('{t} is required');
                         }
                         if (!Number.isFinite(input.{n}) || input.{n} < 0) {
                           throw new ValidationError('{n} must be positive');
                         }
                         if (input.{n} >= MAX_VALUE) {
                           throw new ValidationError('{n} is too large');
                         }
                         return { id: randomUUID(), {t}, {n}: input.{n}, createdAt: new Date() };
                       }
                       """#),
            SourceFile(path: "src/store.ts",
                       thought: "바뀔 때마다 화면에 바로 전달되어야 한다. 저장소가 변화를 직접 알리게 하자.",
                       body: #"""
                       import type { {E} } from './{e}';

                       type Listener = ({es}: readonly {E}[]) => void;

                       export class {E}Store {
                         private readonly items = new Map<string, {E}>();
                         private readonly listeners = new Set<Listener>();

                         add({e}: {E}): void {
                           this.items.set({e}.id, {e});
                           this.publish();
                         }

                         get(id: string): {E} | undefined {
                           return this.items.get(id);
                         }

                         remove(id: string): boolean {
                           const removed = this.items.delete(id);
                           if (removed) this.publish();
                           return removed;
                         }

                         list(): readonly {E}[] {
                           return [...this.items.values()].sort(
                             (a, b) => b.createdAt.getTime() - a.createdAt.getTime(),
                           );
                         }

                         subscribe(listener: Listener): () => void {
                           this.listeners.add(listener);
                           listener(this.list());
                           return () => this.listeners.delete(listener);
                         }

                         private publish(): void {
                           const snapshot = this.list();
                           for (const listener of this.listeners) listener(snapshot);
                         }
                       }
                       """#),
            SourceFile(path: "src/server.ts",
                       thought: "새로고침 없이 갱신되어야 하니 연결을 열어두고 변화만 흘려보낸다.",
                       body: #"""
                       import { Hono } from 'hono';
                       import { streamSSE } from 'hono/streaming';
                       import { create{E}, ValidationError } from './{e}';
                       import { {E}Store } from './store';

                       const store = new {E}Store();
                       export const app = new Hono();

                       app.get('/{es}', (c) => c.json(store.list()));

                       app.get('/{es}/:id', (c) => {
                         const {e} = store.get(c.req.param('id'));
                         return {e} ? c.json({e}) : c.json({ error: 'not found' }, 404);
                       });

                       app.post('/{es}', async (c) => {
                         try {
                           const {e} = create{E}(await c.req.json());
                           store.add({e});
                           return c.json({e}, 201);
                         } catch (error) {
                           if (error instanceof ValidationError) {
                             return c.json({ error: error.message }, 422);
                           }
                           throw error;
                         }
                       });

                       app.get('/events', (c) =>
                         streamSSE(c, async (stream) => {
                           const stop = store.subscribe(({es}) => {
                             void stream.writeSSE({ data: JSON.stringify({es}) });
                           });
                           stream.onAbort(stop);
                           while (!stream.aborted) await stream.sleep(15_000);
                         }),
                       );
                       """#),
            SourceFile(path: "src/{E}List.tsx",
                       thought: "화면은 단순하게. 비어 있을 때 무엇을 해야 하는지도 알려줘야 한다.",
                       body: #"""
                       import { useEffect, useMemo, useState } from 'react';
                       import type { {E} } from './{e}';

                       export function {E}List() {
                         const [{es}, set{E}s] = useState<{E}[]>([]);
                         const [query, setQuery] = useState('');

                         useEffect(() => {
                           const events = new EventSource('/events');
                           events.onmessage = (e) => set{E}s(JSON.parse(e.data));
                           return () => events.close();
                         }, []);

                         const visible = useMemo(
                           () => {es}.filter((item) => item.{t}.includes(query)),
                           [{es}, query],
                         );

                         if ({es}.length === 0) {
                           return <p className="empty">첫 항목을 추가해 보세요.</p>;
                         }

                         return (
                           <section>
                             <input
                               value={query}
                               onChange={(e) => setQuery(e.target.value)}
                               placeholder="검색"
                             />
                             <ul>
                               {visible.map((item) => (
                                 <li key={item.id}>
                                   <strong>{item.{t}}</strong>
                                   <meter max={{max}} value={item.{n}} />
                                 </li>
                               ))}
                             </ul>
                           </section>
                         );
                       }
                       """#),
            SourceFile(path: "test/{e}.test.ts",
                       thought: "규칙마다 테스트를 하나씩. 실패했을 때 이름만 보고 원인을 알 수 있어야 한다.",
                       body: #"""
                       import { describe, expect, it, vi } from 'vitest';
                       import { MAX_VALUE, create{E}, ValidationError } from '../src/{e}';
                       import { {E}Store } from '../src/store';

                       const make = ({n} = 1, {t} = 'sample') => create{E}({ {t}, {n} });

                       describe('{e}', () => {
                         it('accepts upper limit', () => {
                           expect(make(MAX_VALUE).{n}).toBe(MAX_VALUE);
                         });

                         it.each([-1, NaN, MAX_VALUE + 1])('rejects %s', (value) => {
                           expect(() => make(value)).toThrow(ValidationError);
                         });

                         it('trims {t}', () => {
                           expect(make(1, '  a ').{t}).toBe('a');
                         });

                         it('notifies subscribers', () => {
                           const store = new {E}Store();
                           const listener = vi.fn();
                           const stop = store.subscribe(listener);
                           store.add(make());
                           stop();
                           store.add(make());
                           expect(listener).toHaveBeenCalledTimes(2);
                         });
                       });
                       """#),
        ],
        test: "npx vitest run",
        fixPath: "src/{e}.ts",
        wrong: "if (input.{n} >= MAX_VALUE) {",
        right: "if (input.{n} > MAX_VALUE) {",
        release: "npm run build")

    // MARK: Go

    static let go = Stack(
        choice: "동시에 많은 요청이 들어올 일이다. Go 로 작고 단단하게 만들자.",
        setup: "go mod tidy",
        packages: ["go-chi/chi", "google/uuid", "jackc/pgx", "stretchr/testify", "x/sync", "x/time", "rs/zerolog", "caarlos0/env"],
        files: [
            schema,
            SourceFile(path: "internal/{e}/{e}.go",
                       thought: "잘못된 {E} 는 아예 만들어질 수 없게 하자. 그러면 뒤에서 다시 확인할 필요가 없다.",
                       body: #"""
                       package {e}

                       import (
                           "errors"
                           "strings"
                           "time"

                           "github.com/google/uuid"
                       )

                       const MaxValue = {max}

                       var (
                           ErrEmpty    = errors.New("{t} is required")
                           ErrNegative = errors.New("{n} must be positive")
                           ErrTooLarge = errors.New("{n} is too large")
                           ErrNotFound = errors.New("{e} not found")
                       )

                       type {E} struct {
                           ID        string    `json:"id"`
                           {T} string `json:"{t}"`
                           {N} float64 `json:"{n}"`
                           CreatedAt time.Time `json:"created_at"`
                       }

                       func New({t} string, {n} float64) ({E}, error) {
                           {t} = strings.TrimSpace({t})
                           switch {
                           case {t} == "":
                               return {E}{}, ErrEmpty
                           case {n} < 0:
                               return {E}{}, ErrNegative
                           case {n} >= MaxValue:
                               return {E}{}, ErrTooLarge
                           }
                           return {E}{uuid.NewString(), {t}, {n}, time.Now()}, nil
                       }
                       """#),
            SourceFile(path: "internal/{e}/store.go",
                       thought: "읽기가 훨씬 많을 테니 읽기끼리는 서로 막지 않게 잠금을 나눈다.",
                       body: #"""
                       package {e}

                       import (
                           "sort"
                           "sync"
                       )

                       type Store struct {
                           mu    sync.RWMutex
                           items map[string]{E}
                       }

                       func NewStore() *Store {
                           return &Store{items: make(map[string]{E})}
                       }

                       func (s *Store) Add(item {E}) {
                           s.mu.Lock()
                           defer s.mu.Unlock()
                           s.items[item.ID] = item
                       }

                       func (s *Store) Get(id string) ({E}, error) {
                           s.mu.RLock()
                           defer s.mu.RUnlock()
                           item, ok := s.items[id]
                           if !ok {
                               return {E}{}, ErrNotFound
                           }
                           return item, nil
                       }

                       func (s *Store) List() []{E} {
                           s.mu.RLock()
                           out := make([]{E}, 0, len(s.items))
                           for _, item := range s.items {
                               out = append(out, item)
                           }
                           s.mu.RUnlock()
                           sort.Slice(out, func(i, j int) bool {
                               return out[i].CreatedAt.After(out[j].CreatedAt)
                           })
                           return out
                       }
                       """#),
            SourceFile(path: "internal/{e}/worker.go",
                       thought: "들어오는 값을 하나씩 처리하면 밀린다. 일꾼을 여럿 두고 나눠 맡기자.",
                       body: #"""
                       package {e}

                       import (
                           "context"

                           "golang.org/x/sync/errgroup"
                       )

                       type Handler func(context.Context, {E}) error

                       // Process 는 여러 일꾼이 입력을 나눠 처리한다. 하나라도 실패하면 모두 멈춘다.
                       func Process(ctx context.Context, in <-chan {E}, workers int, handle Handler) error {
                           group, ctx := errgroup.WithContext(ctx)
                           for i := 0; i < workers; i++ {
                               group.Go(func() error {
                                   for {
                                       select {
                                       case <-ctx.Done():
                                           return ctx.Err()
                                       case item, ok := <-in:
                                           if !ok {
                                               return nil
                                           }
                                           if err := handle(ctx, item); err != nil {
                                               return err
                                           }
                                       }
                                   }
                               })
                           }
                           return group.Wait()
                       }
                       """#),
            SourceFile(path: "cmd/server/main.go",
                       thought: "종료 신호를 받으면 처리 중인 요청은 끝내고 내려가야 한다.",
                       body: #"""
                       package main

                       import (
                           "context"
                           "encoding/json"
                           "log"
                           "net/http"
                           "os/signal"
                           "syscall"
                           "time"

                           "example.com/app/internal/{e}"
                       )

                       func main() {
                           store := {e}.NewStore()
                           mux := http.NewServeMux()

                           mux.HandleFunc("GET /{es}", func(w http.ResponseWriter, r *http.Request) {
                               reply(w, http.StatusOK, store.List())
                           })
                           mux.HandleFunc("GET /{es}/{id}", func(w http.ResponseWriter, r *http.Request) {
                               item, err := store.Get(r.PathValue("id"))
                               if err != nil {
                                   http.Error(w, err.Error(), http.StatusNotFound)
                                   return
                               }
                               reply(w, http.StatusOK, item)
                           })

                           server := &http.Server{Addr: ":8080", Handler: mux}
                           ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
                           defer stop()

                           go func() {
                               <-ctx.Done()
                               deadline, cancel := context.WithTimeout(context.Background(), 10*time.Second)
                               defer cancel()
                               _ = server.Shutdown(deadline)
                           }()

                           log.Println("listening on", server.Addr)
                           if err := server.ListenAndServe(); err != http.ErrServerClosed {
                               log.Fatal(err)
                           }
                       }

                       func reply(w http.ResponseWriter, status int, body any) {
                           w.Header().Set("Content-Type", "application/json")
                           w.WriteHeader(status)
                           _ = json.NewEncoder(w).Encode(body)
                       }
                       """#),
            SourceFile(path: "internal/{e}/{e}_test.go",
                       thought: "경계에 걸친 값들을 표로 늘어놓고 한 번에 확인하자.",
                       body: #"""
                       package {e}

                       import (
                           "sync"
                           "testing"

                           "github.com/stretchr/testify/require"
                       )

                       func TestNew(t *testing.T) {
                           cases := []struct {
                               name  string
                               text  string
                               value float64
                               want  error
                           }{
                               {"valid", "sample", 1, nil},
                               {"accepts upper limit", "sample", MaxValue, nil},
                               {"rejects above limit", "sample", MaxValue + 1, ErrTooLarge},
                               {"rejects negative", "sample", -1, ErrNegative},
                               {"rejects empty", "  ", 1, ErrEmpty},
                           }
                           for _, tc := range cases {
                               t.Run(tc.name, func(t *testing.T) {
                                   _, err := New(tc.text, tc.value)
                                   require.ErrorIs(t, err, tc.want)
                               })
                           }
                       }

                       func TestConcurrentWrites(t *testing.T) {
                           store := NewStore()
                           var wg sync.WaitGroup
                           for i := 0; i < 100; i++ {
                               wg.Add(1)
                               go func() {
                                   defer wg.Done()
                                   item, _ := New("sample", 1)
                                   store.Add(item)
                               }()
                           }
                           wg.Wait()
                           require.Len(t, store.List(), 100)
                       }
                       """#),
        ],
        test: "go test ./...",
        fixPath: "internal/{e}/{e}.go",
        wrong: "case {n} >= MaxValue:",
        right: "case {n} > MaxValue:",
        release: "go build -trimpath ./cmd/server")
}
