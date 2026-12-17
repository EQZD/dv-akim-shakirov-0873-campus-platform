# Teardown evidence

Run only after exporting required evidence and with explicit approval:

```bash
terraform -chdir=terraform destroy -var=use_existing_instance_profile=false
```

The destroy output must be pasted below after the real environment is decommissioned. No destroy was run during repository preparation.
