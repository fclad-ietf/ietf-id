KDRFC   = kramdown-rfc
XML2RFC = xml2rfc --v3
IDDIFF  = iddiff
IDNITS  = idnits
MKDIR   = mkdir -p
CURL    = curl
GIT     = git
RM      = rm -f
CP      = cp

SRCFILE = draft.md

DISTDIR = dist
PREVDIR = $(DISTDIR)/previous_version
SNAPDIR = $(DISTDIR)/snapshots

DOCNAME = $(shell grep "^docname:" $(SRCFILE) | sed 's/docname:[[:space:]]\([a-z0-9-]\{1,\}\).*/\1/')
REPLACES ?=

AUTH   = $(word 2,$(subst -, ,$(DOCNAME)))
VERNUM = $(lastword $(subst -, ,$(DOCNAME)))

ifneq ($(REPLACES),)
	PREVNAME = $(REPLACES)
	DIFFNAME = $(DOCNAME)-from-$(REPLACES)
else ifneq ($(VERNUM), 00)
	PREVNUM = $(shell v=$(VERNUM); echo `printf "%02d" "$$(($${v##0}-1))"`)
	PREVNAME= $(shell d=$(DOCNAME); echo $${d%-*})-$(PREVNUM)
	DIFFNAME= $(DOCNAME)-from-$(PREVNUM)
endif

LASTSNAPFILE := $(shell ls -1 $(SNAPDIR)/$(DOCNAME)-rev*.txt 2>/dev/null | tail -n 1)
ifeq ($(LASTSNAPFILE),)
	SNAPNAME = $(DOCNAME)-rev1a
else
	LASTSNAPNUM = $(shell echo $(LASTSNAPFILE) | sed 's/.*-rev\([0-9]\{1,\}\)[a-z]\{0,1\}.txt/\1/')
	LASTSNAPLTR = $(shell echo $(LASTSNAPFILE) | sed 's/.*-rev[0-9]\{1,\}\([a-z]\{0,1\}\).txt/\1/')
	ifeq ($(LASTSNAPLTR),z)
		SNAPNUM = $(shell v=$(LASTSNAPNUM); echo "$$(($$v+1))")
		SNAPLTR = a
	else
		SNAPNUM = $(LASTSNAPNUM)
		SNAPLTR = $(shell echo $(LASTSNAPLTR) | tr "a-y" "b-z")
	endif
	SNAPNAME = $(DOCNAME)-rev$(SNAPNUM)$(SNAPLTR)
	SNAPDIFFNAME = $(SNAPNAME)-from-$(LASTSNAPNUM)$(LASTSNAPLTR)
endif

XMLFILE = $(DISTDIR)/$(DOCNAME).xml
TXTFILE = $(DISTDIR)/$(DOCNAME).txt
HTMLFILE= $(DISTDIR)/$(DOCNAME).html
PREVFILE= $(PREVDIR)/$(PREVNAME).txt
DIFFFILE= $(DISTDIR)/$(DIFFNAME).html
SNAPFILE= $(SNAPDIR)/$(SNAPNAME).txt
SNAPDIFFFILE= $(SNAPDIR)/$(SNAPDIFFNAME).html

.PHONY: all xml txt html diff idnits snapshot tag bump git-isclean git-ismaster clean cleanall

.DELETE_ON_ERROR:

all: txt

$(DISTDIR):
	@$(MKDIR) $@

$(PREVDIR):
	@$(MKDIR) $@

$(SNAPDIR):
	@$(MKDIR) $@

$(XMLFILE): $(SRCFILE) | $(DISTDIR)
	@$(KDRFC) $< > $@
	@echo "Remember to run \"make tag\" after submitting this I-D to the datatracker."

$(TXTFILE): $(XMLFILE)
	@$(XML2RFC) --text $<

$(HTMLFILE): $(XMLFILE)
	@$(XML2RFC) --html $<

$(PREVFILE): | $(PREVDIR)
ifeq ($(PREVNAME),)
	$(error Cannot find previous version)
endif
	@$(CURL) -fsSL https://www.ietf.org/archive/id/$(PREVNAME).txt --output $@

$(DIFFFILE): $(PREVFILE) $(TXTFILE)
	@$(IDDIFF) $^ > $@
	@echo " Created diff file $@"

$(SNAPFILE): $(TXTFILE) | $(SNAPDIR)
	@$(CP) $< $@
	@echo "Created snapshot file $@."

xml: $(XMLFILE)

txt: $(TXTFILE)

html: $(HTMLFILE)

diff: $(DIFFFILE)

idnits: $(XMLFILE)
	@$(IDNITS) $<

snapshot: $(SNAPFILE)
ifeq ($(LASTSNAPFILE),)
	@echo "Skipped creating diff: no previous snapshot found."
else
	@$(IDDIFF) $(LASTSNAPFILE) $(SNAPFILE) > $(SNAPDIFFFILE)
	@echo "Created snapshot diff file $(SNAPDIFFFILE)."
endif

tag: git-ismaster git-isclean
	@$(GIT) tag -a $(DOCNAME) -m "Submitted document $(DOCNAME)"
	@echo "Tag $(DOCNAME) successfully created."
	@echo
	@echo "Don't forget to push it with:"
	@echo "   $(GIT) push --tags"
	@echo
	@echo "If not done already, you may delete the old revision branch with:"
	@echo "   $(GIT) branch -d revision/$(AUTH)-$(VERNUM); $(GIT) remote prune origin"
	@echo
	@echo "You may also initialize a new revision with:"
	@echo "   make bump"
	@echo

bump: git-ismaster git-isclean
	$(eval NEXTVERNUM := $(shell v=$(VERNUM); printf "%02d" "$$(($${v##0}+1))"))
	@$(GIT) checkout -b revision/$(AUTH)-$(NEXTVERNUM)
	@sed -i 's/^\(docname:[[:space:]][a-z0-9-]\{1,\}-\)[0-9]\{1,\}/\1$(NEXTVERNUM)/' $(SRCFILE)
	@$(GIT) add $(SRCFILE)
	@$(GIT) commit -m "bump to revision $(AUTH) -$(NEXTVERNUM)"
	@echo "Push the new branch with:"
	@echo "   $(GIT) push -u origin revision/$(AUTH)-$(NEXTVERNUM)"
	@echo

git-isclean:
	@test -z "$$($(GIT) status --porcelain --untracked-files=no)" || { echo "Working directory is dirty" >&2; exit 1; }

git-ismaster:
	@test "$$($(GIT) rev-parse --abbrev-ref HEAD)" = master || { echo "Not on master branch" >&2; exit 1; }

clean:
	@$(RM) $(DISTDIR)/*.txt $(DISTDIR)/*.html $(DISTDIR)/*.xml

cleanall: clean
	@$(RM) $(PREVFILE)
	@rmdir $(PREVDIR) $(DISTDIR) 2>/dev/null || true
