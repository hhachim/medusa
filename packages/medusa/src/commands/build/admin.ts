import { Compiler } from "@medusajs/framework/build-tools"
import { ContainerRegistrationKeys } from "@medusajs/framework/utils"
import { initializeContainer } from "../../loaders"

export default async function buildAdmin({
  directory,
  adminOnly,
}: {
  directory: string
  adminOnly: boolean
}) {
  const container = await initializeContainer(directory, {
    skipDbConnection: true,
    throwOnError: false,
  })
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)

  const compiler = new Compiler(directory, logger)
  const tsConfig = await compiler.loadTSConfigFile()
  if (!tsConfig) {
    logger.error("Unable to load TypeScript config for admin build")
    process.exit(1)
  }

  const bundler = await import("@medusajs/admin-bundler")
  const ok = await compiler.buildAppFrontend(adminOnly, tsConfig, bundler)
  process.exit(ok ? 0 : 1)
}
