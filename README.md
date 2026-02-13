# Nova Flow

Nova Flow is an AI-powered development workflow tool that coordinates [Cursor Background Agents](https://docs.cursor.com/background-agent) to take a team from idea to pull request. It provides a structured pipeline — **Intake, Plan, Approve, Build** — where AI agents handle planning and execution while humans stay in control of decisions.

## How It Works

1. **Intake** — Describe what you want to build in plain language. An AI agent asks clarifying questions and produces a structured plan (user story, scenarios, acceptance criteria).
2. **Plan** — Review and edit the generated plan. Attach design guidance (Figma links, screenshots) and generate technical implementation plans.
3. **Approve** — The team reviews the plan. PMs, designers, and developers each see requests that need their input.
4. **Build** — Launch a Cursor Background Agent that implements the plan, commits code, and opens a pull request.

## Tech Stack

| Layer | Technology |
|---|---|
| Backend | Ruby on Rails 8.1 |
| Database | PostgreSQL (Supabase) |
| Frontend | Hotwire (Turbo + Stimulus) |
| Styling | Tailwind CSS |
| State machine | AASM |
| HTTP client | Faraday |
| Background jobs | Solid Queue |
| Deployment | Kamal |

## Prerequisites

- Ruby 3.2.2
- PostgreSQL (or a [Supabase](https://supabase.com) project)
- Bundler
- A [Cursor API key](https://cursor.com/settings)

## Setup

```bash
cd nova-flow

# Install dependencies
bundle install

# Configure environment variables
cp .env.example .env
# Edit .env with your values (see Environment Variables below)

# Prepare the database
bin/rails db:prepare

# Start the development server (Rails + Tailwind watcher)
bin/dev
```

The app runs on **http://localhost:3001** by default.

You can also use `bin/setup` which installs dependencies, prepares the database, and optionally starts the server.

## Environment Variables

| Variable | Description |
|---|---|
| `SUPABASE_DATABASE_URL` | PostgreSQL connection URI. Get from Supabase Dashboard → Settings → Database → Connection string (URI) |
| `CURSOR_API_KEY` | API key for Cursor Background Agents. Get from [cursor.com/settings](https://cursor.com/settings) → API Keys |

## CLI

Nova Flow includes a CLI (`bin/nova`) for managing projects and requests from the terminal.

### Projects

```bash
bin/nova project_create "My App" https://github.com/org/my-app
bin/nova project_list
bin/nova project_configure PROJECT_ID
bin/nova project_context PROJECT_ID --file path/to/context.md
```

### Requests

```bash
bin/nova request_create PROJECT_ID "Add user authentication"
bin/nova request_list PROJECT_ID
bin/nova request_status REQUEST_ID
bin/nova review REQUEST_ID          # Show agent conversation
bin/nova comment REQUEST_ID "Use JWT tokens"
bin/nova build REQUEST_ID           # Launch execution agent
bin/nova complete REQUEST_ID        # Mark complete and save execution
```

## Project Configuration for Agents

Each repository that will run Cursor Background Agents needs:

1. A `.cursor/nova-context.md` file with project context for the agents
2. A `.cursor/environment.json` for Cursor environment configuration
3. The project marked as configured via `bin/nova project_configure PROJECT_ID` or through the web UI

## Key Concepts

- **Project** — A codebase/repository with assigned team members (PM, Designer, Developer)
- **Request** — A unit of work that moves through the workflow pipeline
- **Plan** — A versioned implementation plan attached to a request
- **Design Guidance** — Figma links, design specs, and screenshots for the execution agent
- **Technical Guidance** — AI-generated implementation plan with technical details
- **Decomposition Plan** — Breaks large initiatives/epics into multiple smaller requests
- **Execution** — The result of a build: PR URL and summary

## Development

```bash
# Run tests
bundle exec rails test

# Lint
bin/rubocop

# Security scan
bin/brakeman
```

## Troubleshooting

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for common issues including GitHub PR creation errors, agent troubleshooting, and more.
