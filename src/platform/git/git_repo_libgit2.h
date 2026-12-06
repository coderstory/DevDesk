// src/platform/git/git_repo_libgit2.h
// POC-5 对照用：原 libgit2 后端的同构实现，类名 Libgit2Repo（生产 Repo 已改走系统
// git CLI，见 git_repo.cpp）。接口与 platform::git::Repo 逐方法对齐、共用 git_repo.h
// 的数据结构，供差分对照探针（tests/probes/p5_compare_probe.cpp，不入库）在同一
// fixture 仓上逐字段比较。生产代码不得引用本类；libgit2 整体移除后本文件随删。
#pragma once

#include <filesystem>
#include <memory>
#include <string>

#include "core/result.h"
#include "platform/git/git_repo.h"

namespace platform::git {

class Libgit2Repo {
public:
    static core::Result<Libgit2Repo> open(const std::filesystem::path& dir);

    ~Libgit2Repo();
    Libgit2Repo(Libgit2Repo&& other) noexcept;
    Libgit2Repo& operator=(Libgit2Repo&& other) noexcept;
    Libgit2Repo(const Libgit2Repo&) = delete;
    Libgit2Repo& operator=(const Libgit2Repo&) = delete;

    const std::filesystem::path& workdir() const;

    core::Result<StatusSnapshot> status();
    core::Result<DiffResult> diff(DiffBasis basis, const std::string& pathFilter = {});
    core::Result<bool> isIgnored(const std::string& path);
    core::Result<DiffResult> blame(const std::string& path);

private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
    explicit Libgit2Repo(std::unique_ptr<Impl> impl);
};

} // namespace platform::git
