{#-
    Environment macros for a multi-environment dbt setup.

    dbt_env()          resolve + validate DBT_ENV (default 'dev'); raises on an unknown value.
    is_deployed()      true only for a deployed connection (target.name == 'prod').
    assert_valid_env() on-run-start guard; calls dbt_env() for its side effect, renders empty.
-#}

{% macro dbt_env() %}
    {%- set env = env_var('DBT_ENV', 'dev') | lower -%}
    {%- set valid = ['prod', 'stage', 'tst', 'dev'] -%}
    {%- if env not in valid -%}
        {{ exceptions.raise_compiler_error("Unknown DBT_ENV: '" ~ env ~ "'. Valid: " ~ valid | join(', ')) }}
    {%- endif -%}
    {{ return(env) }}
{% endmacro %}

{% macro is_deployed() %}
    {{ return(target.name in ['prod']) }}
{% endmacro %}

{% macro assert_valid_env() %}{% do dbt_env() %}{% endmacro %}
