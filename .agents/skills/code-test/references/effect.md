# Effect tests

The conventions for testing Effect code are code rules in `docs/code/`. Load them through `/code-rules`.

## A plain effect

`tests-functions`, "Arrange the body as Given, When, Then".

## A typed failure

`tests-assertions`, "Check the failure and its data".

## Time

`tests-functions`, "Wait for the outcome".

## A dependency

`tests-organization`, "Replace dependencies at the boundary", and `tests-functions`, "Keep fixtures as local as their state".

## An HTTP call

`tests-organization`, "Answer an HTTP call with a prepared response".

## Real services

`tests-functions`, "Wait for the outcome".
