import {
  id = "wikven:17638220"
  to = github_repository_ruleset.default
}
resource "github_repository_ruleset" "default" {
  name        = "default"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  # Declare bypass actors only on local PAT runs; they're admin-only and unreadable by CI's token.
  dynamic "bypass_actors" {
    for_each = var.github_actions ? [] : [
      { actor_id = 5, actor_type = "RepositoryRole" }, # Repository admin
      { actor_id = 17810468, actor_type = "Team" },    # chaotic-ground/publishers
    ]
    content {
      actor_id    = bypass_actors.value.actor_id
      actor_type  = bypass_actors.value.actor_type
      bypass_mode = "always"
    }
  }

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    # Protect default branch: block deletion and force-pushes, and require a PR for every change.
    deletion         = true
    non_fast_forward = true
    update           = false

    # Squash is the only merge method the repository allows, so main is linear however this is
    # set: requiring it would forbid nothing that can happen here.
    required_linear_history = false
    required_signatures     = false

    pull_request {
      dismiss_stale_reviews_on_push     = false
      require_code_owner_review         = false
      require_last_push_approval        = false
      required_approving_review_count   = 0
      required_review_thread_resolution = false
    }

    # Required: lint jobs, semantic-pull-request, and every job that runs the extension against a
    # real MediaWiki (integration_id 15368 = GitHub Actions app).
    required_status_checks {
      do_not_enforce_on_create             = false
      strict_required_status_checks_policy = false

      dynamic "required_check" {
        for_each = [
          "biome",
          "caddy",
          "composer-test",
          "coverage",
          "docker-image",
          "mago",
          "no-long-comments",
          "phan (REL1_47)",
          "phan (master)",
          "phpcs",
          "phpunit (REL1_47)",
          "phpunit (master)",
          "repository-only",
          "rumdl",
          "semantic-pull-request",
          "smoke",
          "taplo",
          "typos",
          "yamllint",
          "zizmor",
        ]
        content {
          context        = required_check.value
          integration_id = 15368
        }
      }
    }
  }
}

import {
  id = "wikven:23599626"
  to = github_repository_ruleset.pages
}

# What the published site is made of. gh-pages holds what a push to main baked; previews holds
# what each open pull request baked, under pr-preview/. Neither is served -- publish-pages.yml
# lays the second over the first and hands that to Pages -- but a deletion is still the site gone
# until somebody notices and re-runs a workflow, and every open preview with it.
#
# Deletion is all this blocks. The actions that write these branches force-push, so
# non_fast_forward would stop the writing rather than protect anything. No bypass actors either:
# nothing here has cause to delete either branch, and the rule stops no push.
resource "github_repository_ruleset" "pages" {
  name        = "built sites"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/gh-pages", "refs/heads/previews"]
      exclude = []
    }
  }

  rules {
    deletion = true
  }
}
