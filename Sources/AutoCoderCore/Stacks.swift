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
    let roles: [String]
    let test: String
    let fixPath: String
    let wrong: String
    let right: String
    let release: String

    static let all = [python, typescript, go]

    private static let schema = SourceFile(
        path: "db/001_{es}.sql",
        thought: "Start with the table. Let the database reject bad values before the code has to.",
        body: #"""
        -- {es}: core data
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
        choice: "I want a working shape quickly, so Python it is. Keep the type hints thorough.",
        setup: "uv sync",
        packages: ["fastapi", "pydantic", "uvicorn", "httpx", "pytest", "anyio", "starlette", "aiosqlite", "ruff", "orjson"],
        files: [
            schema,
            SourceFile(path: "app/models.py",
                       thought: "What does a single {E} need to know? {t}, {n}, and when it was created. That's enough.",
                       body: #"""
                       from dataclasses import dataclass, field
                       from datetime import datetime, timezone
                       from uuid import uuid4

                       MAX_VALUE = {max}


                       class Invalid{E}(ValueError):
                           """Value breaks a rule"""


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
                       thought: "Keep storage separate. If the database changes later, nothing else should have to.",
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
                       thought: "This is where the real value is: find values far from the average and flag them early.",
                       body: #"""
                       from collections import defaultdict
                       from statistics import mean, pstdev

                       from app.models import {E}


                       def summarize({es}: list[{E}]) -> dict[str, float]:
                           """Average {n} per {t}"""
                           groups: dict[str, list[float]] = defaultdict(list)
                           for {e} in {es}:
                               groups[{e}.{t}].append({e}.{n})
                           return {key: mean(values) for key, values in groups.items()}


                       def outliers({es}: list[{E}], sigma: float = 2.0) -> list[{E}]:
                           """Items at least sigma deviations from the mean"""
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
                       thought: "Keep the API thin: check the input and pass it on. Error messages should be readable by humans.",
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
                       thought: "Test the cases that should fail even more closely than the ones that should work.",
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
        roles: ["DATABASE", "MODELS", "REPOSITORY", "SERVICE", "API", "TESTS"],
        test: "pytest -q",
        fixPath: "app/models.py",
        wrong: "if self.{n} >= MAX_VALUE:",
        right: "if self.{n} > MAX_VALUE:",
        release: "docker build -t {e}-api .")

    // MARK: TypeScript

    static let typescript = Stack(
        choice: "I'd like one language all the way to the UI. TypeScript for both server and client.",
        setup: "npm install",
        packages: ["typescript", "react", "react-dom", "vite", "vitest", "hono", "zod", "drizzle-orm", "@types/node", "eslint"],
        files: [
            schema,
            SourceFile(path: "src/{e}.ts",
                       thought: "Write the input rules in one place, so the server and the UI share them.",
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
                       thought: "Every change should reach the screen right away. Let the store announce its own updates.",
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
                       thought: "It has to update without a refresh, so keep a connection open and stream the changes.",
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
                       thought: "Keep the UI simple. An empty list should also tell people what to do next.",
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
                           return <p className="empty">Add your first {e}.</p>;
                         }

                         return (
                           <section>
                             <input
                               value={query}
                               onChange={(e) => setQuery(e.target.value)}
                               placeholder="Search"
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
                       thought: "One test per rule. When one fails, its name alone should explain why.",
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
        roles: ["DATABASE", "MODEL", "STORE", "SERVER", "UI", "TESTS"],
        test: "npx vitest run",
        fixPath: "src/{e}.ts",
        wrong: "if (input.{n} >= MAX_VALUE) {",
        right: "if (input.{n} > MAX_VALUE) {",
        release: "npm run build")

    // MARK: Go

    static let go = Stack(
        choice: "This will see a lot of requests at once. Build it small and solid in Go.",
        setup: "go mod tidy",
        packages: ["go-chi/chi", "google/uuid", "jackc/pgx", "stretchr/testify", "x/sync", "x/time", "rs/zerolog", "caarlos0/env"],
        files: [
            schema,
            SourceFile(path: "internal/{e}/{e}.go",
                       thought: "Make an invalid {E} impossible to create. Then nothing downstream has to check again.",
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
                       thought: "Reads will far outnumber writes, so split the lock and let readers run side by side.",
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
                       thought: "Handling items one at a time will fall behind. Share the work across several workers.",
                       body: #"""
                       package {e}

                       import (
                           "context"

                           "golang.org/x/sync/errgroup"
                       )

                       type Handler func(context.Context, {E}) error

                       // Process shares the input across workers. If one fails, they all stop.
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
                       thought: "On a shutdown signal, finish the requests in flight before going down.",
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
                       thought: "Lay out the boundary values in a table and check them all in one go.",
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
        roles: ["DATABASE", "MODEL", "STORE", "WORKERS", "SERVER", "TESTS"],
        test: "go test ./...",
        fixPath: "internal/{e}/{e}.go",
        wrong: "case {n} >= MaxValue:",
        right: "case {n} > MaxValue:",
        release: "go build -trimpath ./cmd/server")
}
