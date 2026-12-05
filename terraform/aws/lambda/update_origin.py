"""Keeps CloudFront pointing at the website container's current address.

Fargate gives the container a new public IP (and hostname) every time it starts.
ECS sends a "task is RUNNING" event -> this function finds the NEWEST running
task in the cluster, looks up its public hostname, and sets it as the
CloudFront origin. Visitors keep using the same https://xxxx.cloudfront.net link.

Always using the newest task (instead of the task in the event) means a late
event from an old task that is about to stop can't point CloudFront at the wrong
container. Running it again when nothing changed is harmless.
"""
import os
import time

import boto3
from botocore.exceptions import ClientError

ecs = boto3.client("ecs")
ec2 = boto3.client("ec2")
cloudfront = boto3.client("cloudfront")

CLUSTER = os.environ["CLUSTER"]
DISTRIBUTION_ID = os.environ["DISTRIBUTION_ID"]
ORIGIN_ID = os.environ["ORIGIN_ID"]
REGION = os.environ["AWS_REGION"]  # set automatically by Lambda


def newest_running_task():
    arns = ecs.list_tasks(cluster=CLUSTER, desiredStatus="RUNNING")["taskArns"]
    if not arns:
        return None
    tasks = ecs.describe_tasks(cluster=CLUSTER, tasks=arns)["tasks"]
    running = [t for t in tasks if t.get("lastStatus") == "RUNNING" and t.get("startedAt")]
    return max(running, key=lambda t: t["startedAt"]) if running else None


def public_hostname_of(task):
    """CloudFront needs a hostname, not an IP, so use AWS's public DNS name for the IP."""
    for attachment in task.get("attachments", []):
        if attachment.get("type") != "ElasticNetworkInterface":
            continue
        for item in attachment.get("details", []):
            if item.get("name") != "networkInterfaceId":
                continue
            interfaces = ec2.describe_network_interfaces(
                NetworkInterfaceIds=[item["value"]]
            )["NetworkInterfaces"]
            association = interfaces[0].get("Association", {}) if interfaces else {}
            if association.get("PublicDnsName"):
                return association["PublicDnsName"]
            ip = association.get("PublicIp")
            if ip:
                suffix = "compute-1.amazonaws.com" if REGION == "us-east-1" else f"{REGION}.compute.amazonaws.com"
                return f"ec2-{ip.replace('.', '-')}.{suffix}"
    return None


def point_origin_at(hostname):
    # CloudFront uses an ETag to stop two updates overwriting each other; retry if that happens.
    for attempt in range(5):
        response = cloudfront.get_distribution_config(Id=DISTRIBUTION_ID)
        config, etag = response["DistributionConfig"], response["ETag"]
        origin = next(o for o in config["Origins"]["Items"] if o["Id"] == ORIGIN_ID)

        if origin["DomainName"] == hostname:
            print(f"CloudFront already points at {hostname}")
            return

        old = origin["DomainName"]
        origin["DomainName"] = hostname
        try:
            cloudfront.update_distribution(Id=DISTRIBUTION_ID, IfMatch=etag, DistributionConfig=config)
            print(f"CloudFront origin: {old} -> {hostname}")
            return
        except ClientError as error:
            if error.response["Error"]["Code"] != "PreconditionFailed":
                raise
            time.sleep(2 * (attempt + 1))
    raise RuntimeError("CloudFront kept changing during the update; try again")


def handler(event, context):
    task = newest_running_task()
    if not task:
        print("No running task; nothing to do")
        return

    hostname = public_hostname_of(task)
    if not hostname:
        print(f"Task {task['taskArn']} has no public address yet")
        return

    point_origin_at(hostname)
